use anyhow::{Context, Result};
use clap::{Parser, Subcommand};
use ocap_ai::audio::{extract_audio_16k_mono, read_wav_16k_mono_f32, EnergyVad, SAMPLE_RATE_HZ};
use ocap_ai::downloader::{download_model, DownloadConfig, ModelStore};
use ocap_ai::{ModelRegistry, VadEngine};
use ocap_render::execute_ffmpeg_export;
use ocap_schema::{export_ass, export_srt, CaptionTemplate, Language, Project};
use ocap_timeline::trim_silences;
use std::fs;
use std::path::PathBuf;

#[derive(Parser)]
#[command(
    name = "ocap",
    version,
    about = "OpenCaptions desktop CLI & MCP server"
)]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Inspect, download, and manage ungated on-device LV/EN/RU AI models
    Models {
        #[command(subcommand)]
        action: ModelsAction,
    },
    /// Audio extraction & offline VAD silence trimming
    Audio {
        #[command(subcommand)]
        action: AudioAction,
    },
    /// Validate viral subtitle templates
    Templates {
        #[command(subcommand)]
        action: TemplatesAction,
    },
    /// Create or export .ocap.json projects
    Project {
        #[command(subcommand)]
        action: ProjectAction,
    },
    /// Start the Desktop-only stdio MCP server (JSON-RPC 2.0)
    Mcp,
}

#[derive(Subcommand)]
enum ModelsAction {
    List,
    Status {
        #[arg(long)]
        dir: Option<PathBuf>,
    },
    Download {
        model_id: String,
        #[arg(long)]
        dir: Option<PathBuf>,
    },
    Remove {
        model_id: String,
        #[arg(long)]
        dir: Option<PathBuf>,
    },
}

#[derive(Subcommand)]
enum AudioAction {
    Extract {
        media: PathBuf,
        #[arg(long)]
        out: PathBuf,
    },
    TrimSilences {
        wav: PathBuf,
        #[arg(long, default_value_t = 450)]
        min_pause_ms: u64,
        #[arg(long, default_value_t = 80)]
        padding_ms: u64,
    },
}

#[derive(Subcommand)]
enum TemplatesAction {
    Validate { dir: PathBuf },
}

#[derive(Subcommand)]
enum ProjectAction {
    New {
        name: String,
        #[arg(long, default_value = "lv")]
        lang: String,
        #[arg(long)]
        out: Option<PathBuf>,
    },
    ExportSrt {
        file: PathBuf,
        #[arg(long)]
        out: Option<PathBuf>,
    },
    ExportVideo {
        file: PathBuf,
        #[arg(long)]
        input: PathBuf,
        #[arg(long)]
        template: PathBuf,
        #[arg(long)]
        out: PathBuf,
    },
}

fn parse_lang(code: &str) -> Result<Language> {
    match code.to_ascii_lowercase().as_str() {
        "lv" => Ok(Language::Lv),
        "en" => Ok(Language::En),
        "ru" => Ok(Language::Ru),
        "auto" => Ok(Language::Auto),
        other => anyhow::bail!("unsupported language '{other}' (expected lv, en, ru, or auto)"),
    }
}

fn resolve_store(dir: Option<PathBuf>) -> ModelStore {
    ModelStore::new(dir.unwrap_or_else(ModelStore::default_root))
}

fn main() -> Result<()> {
    let cli = Cli::parse();

    match cli.command {
        Commands::Models { action } => match action {
            ModelsAction::List => {
                println!(
                    "{:<34} {:<14} {:<13} {:>7}  LANGS",
                    "MODEL ID", "KIND", "RUNTIME", "SIZE"
                );
                println!("{}", "-".repeat(92));
                for m in ModelRegistry::catalog() {
                    println!(
                        "{:<34} {:<14?} {:<13?} {:>5}MB  {}",
                        m.id,
                        m.kind,
                        m.runtime,
                        m.size_mb,
                        m.languages.join(",")
                    );
                }
            }
            ModelsAction::Status { dir } => {
                let store = resolve_store(dir);
                println!("Store: {}", store.root().display());
                println!("{:<34} {:<11} {:>10}  FILES", "MODEL ID", "STATUS", "BYTES");
                println!("{}", "-".repeat(72));
                for st in store.status_all() {
                    let state = if st.installed { "installed" } else { "missing" };
                    println!(
                        "{:<34} {:<11} {:>10}  {}/{}",
                        st.id, state, st.bytes_on_disk, st.installed_files, st.file_count
                    );
                }
            }
            ModelsAction::Download { model_id, dir } => {
                let spec = ModelRegistry::find(&model_id)
                    .with_context(|| format!("unknown model id: {model_id}"))?;
                let store = resolve_store(dir);
                println!(
                    "Downloading {} -> {}",
                    spec.id,
                    store.model_dir(spec.id).display()
                );
                let mut last_pct = 101u64;
                let report = download_model(&store, &spec, &DownloadConfig::default(), |p| {
                    if let Some(total) = p.total_bytes.filter(|&t| t > 0) {
                        let pct = (p.downloaded_bytes * 100) / total;
                        if pct != last_pct && (pct % 20 == 0 || pct == 100) {
                            last_pct = pct;
                            eprintln!(
                                "  {} {pct}% ({}/{total} bytes)",
                                p.filename, p.downloaded_bytes
                            );
                        }
                    }
                })?;
                for f in &report.files {
                    println!(
                        "OK  {} ({} bytes) sha256={} src={}",
                        f.filename, f.bytes, f.sha256, f.source_url
                    );
                }
            }
            ModelsAction::Remove { model_id, dir } => {
                let store = resolve_store(dir);
                if store.remove_model(&model_id)? {
                    println!("Removed {model_id}");
                } else {
                    println!("Model {model_id} was not installed");
                }
            }
        },
        Commands::Audio { action } => match action {
            AudioAction::Extract { media, out } => {
                extract_audio_16k_mono(&media, &out)?;
                println!("Extracted 16kHz mono WAV -> {}", out.display());
            }
            AudioAction::TrimSilences {
                wav,
                min_pause_ms,
                padding_ms,
            } => {
                let pcm = read_wav_16k_mono_f32(&wav)?;
                let total_ms = (pcm.len() as u64 * 1000) / SAMPLE_RATE_HZ as u64;
                let speech = EnergyVad::default().detect_speech(&pcm)?;
                let kept = trim_silences(&speech, min_pause_ms, padding_ms, total_ms);
                println!("{}", serde_json::to_string_pretty(&kept)?);
            }
        },
        Commands::Templates {
            action: TemplatesAction::Validate { dir },
        } => {
            let mut count = 0usize;
            for entry in fs::read_dir(&dir)
                .with_context(|| format!("failed to read templates directory: {}", dir.display()))?
            {
                let path = entry?.path();
                if path.extension().and_then(|s| s.to_str()) == Some("json") {
                    let raw = fs::read_to_string(&path)?;
                    let tpl: CaptionTemplate = serde_json::from_str(&raw)
                        .with_context(|| format!("invalid JSON in {}", path.display()))?;
                    tpl.validate()
                        .with_context(|| format!("schema error in {}", path.display()))?;
                    println!("OK  {} ({})", tpl.id, tpl.name);
                    count += 1;
                }
            }
            println!("Validated {count} template(s).");
        }
        Commands::Project { action } => match action {
            ProjectAction::New { name, lang, out } => {
                let project = Project::new(name, parse_lang(&lang)?);
                project.validate()?;
                let json = serde_json::to_string_pretty(&project)?;
                if let Some(path) = out {
                    fs::write(&path, &json)?;
                    println!("Wrote {}", path.display());
                } else {
                    println!("{json}");
                }
            }
            ProjectAction::ExportSrt { file, out } => {
                let raw = fs::read_to_string(&file)?;
                let project: Project = serde_json::from_str(&raw)?;
                project.validate()?;
                let srt = export_srt(&project.transcript);
                if let Some(path) = out {
                    fs::write(&path, &srt)?;
                    println!("Wrote {}", path.display());
                } else {
                    print!("{srt}");
                }
            }
            ProjectAction::ExportVideo {
                file,
                input,
                template,
                out,
            } => {
                let raw = fs::read_to_string(&file)?;
                let project: Project = serde_json::from_str(&raw)?;
                project.validate()?;
                let tpl_raw = fs::read_to_string(&template)?;
                let tpl: CaptionTemplate = serde_json::from_str(&tpl_raw)?;
                tpl.validate()?;

                let ass_text = export_ass(&project.transcript, &tpl, &project.canvas);
                let ass_path = std::env::temp_dir().join(format!("ocap_{}.ass", project.id));
                fs::write(&ass_path, &ass_text)?;
                let res = execute_ffmpeg_export(
                    input.to_str().context("invalid UTF-8 input media path")?,
                    out.to_str().context("invalid UTF-8 output path")?,
                    ass_path.to_str(),
                    Some(project.magic_config.target_lufs),
                    project.magic_config.denoise_enabled,
                );
                let _ = fs::remove_file(&ass_path);
                res.map_err(|e| anyhow::anyhow!(e))?;
                println!("Exported video -> {}", out.display());
            }
        },
        Commands::Mcp => {
            ocap_mcp::run_stdio_server()?;
        }
    }

    Ok(())
}
