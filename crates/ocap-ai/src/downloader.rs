//! Resumable, ungated HTTP downloader and local model store for Hugging Face / GitHub Releases.
//! Supports HTTP `Range` resume (`.part` files), `Retry-After` backoff on `429`/`503`,
//! automatic failover to `fallback_urls`, and full-file SHA-256 verification.

use crate::{AiError, ModelFileSpec, ModelRegistry, ModelSpec};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::thread;
use std::time::Duration;

const COPY_BUF_LEN: usize = 64 * 1024;
const MAX_RETRY_AFTER_SECS: u64 = 30;

#[derive(Debug, Clone)]
pub struct ModelStore {
    root: PathBuf,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct InstalledModelStatus {
    pub id: String,
    pub display_name: String,
    pub installed: bool,
    pub bytes_on_disk: u64,
    pub file_count: usize,
    pub installed_files: usize,
    pub dir: String,
}

#[derive(Debug, Clone)]
pub struct DownloadConfig {
    pub max_retries: u32,
    pub base_backoff_ms: u64,
    pub user_agent: String,
}

impl Default for DownloadConfig {
    fn default() -> Self {
        Self {
            max_retries: 4,
            base_backoff_ms: 500,
            user_agent: format!(
                "OpenCaptions/{} (MIT; ungated-hf)",
                env!("CARGO_PKG_VERSION")
            ),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DownloadProgress {
    pub model_id: String,
    pub filename: String,
    pub downloaded_bytes: u64,
    pub total_bytes: Option<u64>,
    pub resumed_from: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DownloadedFileReport {
    pub filename: String,
    pub path: String,
    pub bytes: u64,
    pub sha256: String,
    pub source_url: String,
    pub resumed_from: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DownloadReport {
    pub model_id: String,
    pub dir: String,
    pub files: Vec<DownloadedFileReport>,
}

impl ModelStore {
    pub fn new(root: impl Into<PathBuf>) -> Self {
        Self { root: root.into() }
    }

    pub fn default_root() -> PathBuf {
        if let Some(dir) = std::env::var_os("LOCALAPPDATA") {
            return PathBuf::from(dir).join("OpenCaptions").join("models");
        }
        if let Some(home) = std::env::var_os("HOME") {
            return PathBuf::from(home).join(".opencaptions").join("models");
        }
        PathBuf::from(".opencaptions").join("models")
    }

    pub fn root(&self) -> &Path {
        &self.root
    }

    pub fn model_dir(&self, model_id: &str) -> PathBuf {
        self.root.join(model_id)
    }

    pub fn is_installed(&self, spec: &ModelSpec) -> bool {
        let dir = self.model_dir(spec.id);
        spec.files.iter().all(|f| {
            fs::metadata(dir.join(f.filename))
                .map(|m| m.is_file() && m.len() > 0)
                .unwrap_or(false)
        })
    }

    pub fn status_all(&self) -> Vec<InstalledModelStatus> {
        ModelRegistry::catalog()
            .into_iter()
            .map(|spec| self.status_for(&spec))
            .collect()
    }

    pub fn status_for(&self, spec: &ModelSpec) -> InstalledModelStatus {
        let dir = self.model_dir(spec.id);
        let mut bytes_on_disk = 0u64;
        let mut installed_files = 0usize;
        for f in spec.files {
            if let Ok(meta) = fs::metadata(dir.join(f.filename)) {
                if meta.is_file() && meta.len() > 0 {
                    bytes_on_disk += meta.len();
                    installed_files += 1;
                }
            }
        }
        InstalledModelStatus {
            id: spec.id.to_string(),
            display_name: spec.display_name.to_string(),
            installed: installed_files == spec.files.len() && !spec.files.is_empty(),
            bytes_on_disk,
            file_count: spec.files.len(),
            installed_files,
            dir: dir.display().to_string(),
        }
    }

    pub fn remove_model(&self, model_id: &str) -> Result<bool, AiError> {
        let dir = self.model_dir(model_id);
        if dir.exists() {
            fs::remove_dir_all(&dir)?;
            Ok(true)
        } else {
            Ok(false)
        }
    }
}

pub fn sha256_file(path: &Path) -> Result<String, AiError> {
    let mut file = File::open(path)?;
    let mut hasher = Sha256::new();
    let mut buf = vec![0u8; COPY_BUF_LEN];
    loop {
        let n = file.read(&mut buf)?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(to_hex(&hasher.finalize()))
}

fn to_hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        use std::fmt::Write as _;
        let _ = write!(s, "{b:02x}");
    }
    s
}

fn parse_retry_after_secs(val: Option<&str>) -> Option<u64> {
    val?.trim()
        .parse::<u64>()
        .ok()
        .map(|s| s.min(MAX_RETRY_AFTER_SECS))
}

fn parse_content_total(
    status: u16,
    content_len: Option<u64>,
    content_range: Option<&str>,
    resumed: u64,
) -> Option<u64> {
    if status == 206 {
        if let Some(cr) = content_range {
            if let Some((_, total_str)) = cr.rsplit_once('/') {
                if let Ok(total) = total_str.trim().parse::<u64>() {
                    return Some(total);
                }
            }
        }
        return content_len.map(|l| resumed + l);
    }
    content_len
}

fn build_agent() -> ureq::Agent {
    let config = ureq::Agent::config_builder()
        .http_status_as_error(false)
        .timeout_connect(Some(Duration::from_secs(20)))
        .timeout_recv_response(Some(Duration::from_secs(60)))
        .build();
    config.new_agent()
}

pub fn download_model<F>(
    store: &ModelStore,
    spec: &ModelSpec,
    config: &DownloadConfig,
    mut on_progress: F,
) -> Result<DownloadReport, AiError>
where
    F: FnMut(DownloadProgress),
{
    let dir = store.model_dir(spec.id);
    fs::create_dir_all(&dir)?;

    let agent = build_agent();
    let mut reports = Vec::with_capacity(spec.files.len());

    for file_spec in spec.files {
        let rep = download_single_file(&agent, spec.id, &dir, file_spec, config, &mut on_progress)?;
        reports.push(rep);
    }

    Ok(DownloadReport {
        model_id: spec.id.to_string(),
        dir: dir.display().to_string(),
        files: reports,
    })
}

fn download_single_file<F>(
    agent: &ureq::Agent,
    model_id: &str,
    dir: &Path,
    file_spec: &ModelFileSpec,
    config: &DownloadConfig,
    on_progress: &mut F,
) -> Result<DownloadedFileReport, AiError>
where
    F: FnMut(DownloadProgress),
{
    let final_path = dir.join(file_spec.filename);
    if final_path.is_file() {
        let meta = fs::metadata(&final_path)?;
        if meta.len() > 0 {
            let hash = sha256_file(&final_path)?;
            if let Some(expected) = file_spec.expected_sha256 {
                if !hash.eq_ignore_ascii_case(expected) {
                    let _ = fs::remove_file(&final_path);
                } else {
                    return Ok(DownloadedFileReport {
                        filename: file_spec.filename.to_string(),
                        path: final_path.display().to_string(),
                        bytes: meta.len(),
                        sha256: hash,
                        source_url: file_spec.primary_url.to_string(),
                        resumed_from: meta.len(),
                    });
                }
            } else {
                return Ok(DownloadedFileReport {
                    filename: file_spec.filename.to_string(),
                    path: final_path.display().to_string(),
                    bytes: meta.len(),
                    sha256: hash,
                    source_url: file_spec.primary_url.to_string(),
                    resumed_from: meta.len(),
                });
            }
        }
    }

    let part_path = dir.join(format!("{}.part", file_spec.filename));
    let mut urls = Vec::with_capacity(1 + file_spec.fallback_urls.len());
    urls.push(file_spec.primary_url);
    urls.extend_from_slice(file_spec.fallback_urls);

    let mut last_err = String::new();

    for url in urls {
        let mut range_reset_done = false;
        for attempt in 0..=config.max_retries {
            let existing = fs::metadata(&part_path)
                .map(|m| if m.is_file() { m.len() } else { 0 })
                .unwrap_or(0);

            let mut req = agent.get(url).header("User-Agent", &config.user_agent);
            if existing > 0 {
                req = req.header("Range", format!("bytes={existing}-"));
            }

            let resp = match req.call() {
                Ok(r) => r,
                Err(e) => {
                    last_err = format!("{url}: transport error: {e}");
                    if attempt < config.max_retries {
                        let backoff = config
                            .base_backoff_ms
                            .saturating_mul(1u64 << attempt.min(5));
                        thread::sleep(Duration::from_millis(backoff));
                        continue;
                    }
                    break;
                }
            };

            let status = resp.status().as_u16();
            if status == 404 {
                last_err = format!("{url}: HTTP 404 Not Found");
                break; // Fail over immediately to next fallback URL.
            }

            if status == 416 && existing > 0 && !range_reset_done {
                range_reset_done = true;
                let _ = fs::remove_file(&part_path);
                continue;
            }

            if status == 429 || status == 503 || (500..=599).contains(&status) {
                let retry_after = resp
                    .headers()
                    .get("retry-after")
                    .and_then(|v| v.to_str().ok());
                let wait_ms = parse_retry_after_secs(retry_after)
                    .map(|s| s * 1000)
                    .unwrap_or_else(|| {
                        config
                            .base_backoff_ms
                            .saturating_mul(1u64 << attempt.min(5))
                    });
                last_err = format!("{url}: HTTP {status}");
                if attempt < config.max_retries {
                    thread::sleep(Duration::from_millis(wait_ms));
                    continue;
                }
                break;
            }

            if status != 200 && status != 206 {
                last_err = format!("{url}: unexpected HTTP {status}");
                break;
            }

            let content_len = resp
                .headers()
                .get("content-length")
                .and_then(|v| v.to_str().ok())
                .and_then(|s| s.trim().parse::<u64>().ok());
            let content_range = resp
                .headers()
                .get("content-range")
                .and_then(|v| v.to_str().ok())
                .map(|s| s.to_string());

            let (mut out_file, resumed_from) = if status == 206 && existing > 0 {
                let f = OpenOptions::new()
                    .create(true)
                    .append(true)
                    .open(&part_path)?;
                (f, existing)
            } else {
                let f = File::create(&part_path)?;
                (f, 0)
            };

            let total_bytes =
                parse_content_total(status, content_len, content_range.as_deref(), resumed_from);
            let mut downloaded = resumed_from;
            let mut reader = resp.into_body().into_reader();
            let mut buf = vec![0u8; COPY_BUF_LEN];

            loop {
                let n = reader.read(&mut buf)?;
                if n == 0 {
                    break;
                }
                out_file.write_all(&buf[..n])?;
                downloaded += n as u64;
                on_progress(DownloadProgress {
                    model_id: model_id.to_string(),
                    filename: file_spec.filename.to_string(),
                    downloaded_bytes: downloaded,
                    total_bytes,
                    resumed_from,
                });
            }
            out_file.flush()?;
            drop(out_file);

            let hash = sha256_file(&part_path)?;
            if let Some(expected) = file_spec.expected_sha256 {
                if !hash.eq_ignore_ascii_case(expected) {
                    let _ = fs::remove_file(&part_path);
                    return Err(AiError::ChecksumMismatch {
                        file: file_spec.filename.to_string(),
                        expected: expected.to_string(),
                        actual: hash,
                    });
                }
            }

            if final_path.exists() {
                let _ = fs::remove_file(&final_path);
            }
            fs::rename(&part_path, &final_path)?;

            return Ok(DownloadedFileReport {
                filename: file_spec.filename.to_string(),
                path: final_path.display().to_string(),
                bytes: downloaded,
                sha256: hash,
                source_url: url.to_string(),
                resumed_from,
            });
        }
    }

    Err(AiError::Download(format!(
        "failed to download {} for {model_id}: {last_err}",
        file_spec.filename
    )))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{InferenceRuntime, ModelKind};
    use std::io::{BufRead, BufReader};
    use std::net::TcpListener;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::sync::Arc;

    fn temp_dir(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "ocap_dl_test_{tag}_{}",
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn sha256_bytes(data: &[u8]) -> String {
        let mut h = Sha256::new();
        h.update(data);
        to_hex(&h.finalize())
    }

    fn leak_str(s: String) -> &'static str {
        Box::leak(s.into_boxed_str())
    }

    fn leak_files(files: Vec<ModelFileSpec>) -> &'static [ModelFileSpec] {
        Box::leak(files.into_boxed_slice())
    }

    fn leak_urls(urls: Vec<&'static str>) -> &'static [&'static str] {
        Box::leak(urls.into_boxed_slice())
    }

    fn spawn_http_server<F>(max_reqs: usize, handler: F) -> String
    where
        F: Fn(String, Option<String>) -> (u16, String, Vec<(String, String)>, Vec<u8>)
            + Send
            + Sync
            + 'static,
    {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let handler = Arc::new(handler);
        thread::spawn(move || {
            for _ in 0..max_reqs {
                let Ok((mut stream, _)) = listener.accept() else {
                    break;
                };
                let mut reader = BufReader::new(stream.try_clone().unwrap());
                let mut first_line = String::new();
                if reader.read_line(&mut first_line).unwrap_or(0) == 0 {
                    continue;
                }
                let path = first_line
                    .split_whitespace()
                    .nth(1)
                    .unwrap_or("/")
                    .to_string();
                let mut range_hdr = None;
                loop {
                    let mut line = String::new();
                    if reader.read_line(&mut line).unwrap_or(0) == 0 {
                        break;
                    }
                    let trimmed = line.trim();
                    if trimmed.is_empty() {
                        break;
                    }
                    if let Some((k, v)) = trimmed.split_once(':') {
                        if k.eq_ignore_ascii_case("range") {
                            range_hdr = Some(v.trim().to_string());
                        }
                    }
                }
                let (code, reason, headers, body) = handler(path, range_hdr);
                let mut head = format!(
                    "HTTP/1.1 {code} {reason}\r\nContent-Length: {}\r\nConnection: close\r\n",
                    body.len()
                );
                for (k, v) in headers {
                    head.push_str(&format!("{k}: {v}\r\n"));
                }
                head.push_str("\r\n");
                let _ = stream.write_all(head.as_bytes());
                let _ = stream.write_all(&body);
                let _ = stream.flush();
            }
        });
        format!("http://{addr}")
    }

    fn make_spec(id: &'static str, file: ModelFileSpec) -> ModelSpec {
        let files = leak_files(vec![file]);
        ModelSpec {
            id,
            display_name: "Test Model",
            kind: ModelKind::Vad,
            runtime: InferenceRuntime::OnnxRuntime,
            languages: &["all"],
            size_mb: 1,
            quantization: "RAW",
            license: "MIT",
            ungated: true,
            primary_url: files[0].primary_url,
            fallback_urls: files[0].fallback_urls,
            files,
            notes: "",
        }
    }

    #[test]
    fn fresh_download_and_sha256_verification() {
        let payload = b"OpenCaptions-LV-EN-RU-model-bytes".to_vec();
        let expected_hash = sha256_bytes(&payload);
        let payload_srv = payload.clone();
        let base = spawn_http_server(1, move |_, _| {
            (200, "OK".to_string(), vec![], payload_srv.clone())
        });

        let dir = temp_dir("fresh");
        let store = ModelStore::new(&dir);
        let spec = make_spec(
            "test-fresh",
            ModelFileSpec {
                filename: "model.bin",
                primary_url: leak_str(format!("{base}/model.bin")),
                fallback_urls: &[],
                expected_sha256: Some(leak_str(expected_hash.clone())),
            },
        );
        let rep = download_model(&store, &spec, &DownloadConfig::default(), |_| {}).unwrap();
        assert_eq!(rep.files[0].sha256, expected_hash);
        assert!(store.is_installed(&spec));
        assert_eq!(
            fs::read(store.model_dir("test-fresh").join("model.bin")).unwrap(),
            payload
        );
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn sha256_mismatch_is_rejected() {
        let base = spawn_http_server(1, |_, _| {
            (200, "OK".to_string(), vec![], b"corrupted".to_vec())
        });
        let dir = temp_dir("badsha");
        let store = ModelStore::new(&dir);
        let spec = make_spec(
            "test-badsha",
            ModelFileSpec {
                filename: "model.bin",
                primary_url: leak_str(format!("{base}/model.bin")),
                fallback_urls: &[],
                expected_sha256: Some(
                    "0000000000000000000000000000000000000000000000000000000000000000",
                ),
            },
        );
        let err = download_model(&store, &spec, &DownloadConfig::default(), |_| {}).unwrap_err();
        assert!(matches!(err, AiError::ChecksumMismatch { .. }));
        assert!(!store.is_installed(&spec));
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn resumes_partial_download_with_range_206() {
        let full = b"HELLO_WORLD_RESUME_OK".to_vec();
        let expected_hash = sha256_bytes(&full);
        let full_srv = full.clone();
        let saw_range = Arc::new(AtomicUsize::new(0));
        let saw_range_srv = saw_range.clone();

        let base = spawn_http_server(1, move |_, range_hdr| {
            if let Some(r) = range_hdr {
                if r == "bytes=5-" {
                    saw_range_srv.store(1, Ordering::SeqCst);
                    let tail = full_srv[5..].to_vec();
                    return (
                        206,
                        "Partial Content".to_string(),
                        vec![(
                            "Content-Range".to_string(),
                            format!("bytes 5-{}/{}", full_srv.len() - 1, full_srv.len()),
                        )],
                        tail,
                    );
                }
            }
            (200, "OK".to_string(), vec![], full_srv.clone())
        });

        let dir = temp_dir("resume");
        let store = ModelStore::new(&dir);
        let model_dir = store.model_dir("test-resume");
        fs::create_dir_all(&model_dir).unwrap();
        fs::write(model_dir.join("model.bin.part"), &full[..5]).unwrap();

        let spec = make_spec(
            "test-resume",
            ModelFileSpec {
                filename: "model.bin",
                primary_url: leak_str(format!("{base}/model.bin")),
                fallback_urls: &[],
                expected_sha256: Some(leak_str(expected_hash.clone())),
            },
        );
        let rep = download_model(&store, &spec, &DownloadConfig::default(), |_| {}).unwrap();
        assert_eq!(saw_range.load(Ordering::SeqCst), 1);
        assert_eq!(rep.files[0].resumed_from, 5);
        assert_eq!(rep.files[0].sha256, expected_hash);
        assert_eq!(fs::read(model_dir.join("model.bin")).unwrap(), full);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn retries_on_429_with_retry_after() {
        let calls = Arc::new(AtomicUsize::new(0));
        let calls_srv = calls.clone();
        let base = spawn_http_server(2, move |_, _| {
            let n = calls_srv.fetch_add(1, Ordering::SeqCst);
            if n == 0 {
                (
                    429,
                    "Too Many Requests".to_string(),
                    vec![("Retry-After".to_string(), "0".to_string())],
                    b"rate limited".to_vec(),
                )
            } else {
                (200, "OK".to_string(), vec![], b"ok-after-429".to_vec())
            }
        });

        let dir = temp_dir("429");
        let store = ModelStore::new(&dir);
        let cfg = DownloadConfig {
            max_retries: 2,
            base_backoff_ms: 10,
            ..DownloadConfig::default()
        };
        let spec = make_spec(
            "test-429",
            ModelFileSpec {
                filename: "model.bin",
                primary_url: leak_str(format!("{base}/model.bin")),
                fallback_urls: &[],
                expected_sha256: None,
            },
        );
        let rep = download_model(&store, &spec, &cfg, |_| {}).unwrap();
        assert_eq!(calls.load(Ordering::SeqCst), 2);
        assert_eq!(rep.files[0].bytes, 12);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn fails_over_to_fallback_url_on_404() {
        let base = spawn_http_server(2, |path, _| {
            if path == "/missing" {
                (404, "Not Found".to_string(), vec![], b"nope".to_vec())
            } else {
                (200, "OK".to_string(), vec![], b"from-fallback".to_vec())
            }
        });

        let dir = temp_dir("fallback");
        let store = ModelStore::new(&dir);
        let fb_url = leak_str(format!("{base}/mirror"));
        let spec = make_spec(
            "test-fallback",
            ModelFileSpec {
                filename: "model.bin",
                primary_url: leak_str(format!("{base}/missing")),
                fallback_urls: leak_urls(vec![fb_url]),
                expected_sha256: None,
            },
        );
        let rep = download_model(&store, &spec, &DownloadConfig::default(), |_| {}).unwrap();
        assert_eq!(rep.files[0].source_url, fb_url);
        assert_eq!(
            fs::read(store.model_dir("test-fallback").join("model.bin")).unwrap(),
            b"from-fallback"
        );
        let _ = fs::remove_dir_all(&dir);
    }
}
