use ocap_schema::{Language, Project, Transcript};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct TimeRange {
    pub start_ms: u64,
    pub end_ms: u64,
}

impl TimeRange {
    pub fn duration_ms(&self) -> u64 {
        self.end_ms.saturating_sub(self.start_ms)
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub enum TimelineAction {
    DeleteWords(Vec<String>),
    RestoreWords(Vec<String>),
    SetCaptionStyle(String),
    DetectFillers,
    SetCrossfadeMs(u64),
}

/// Omniclip-inspired unidirectional command/state reducer with deterministic undo/redo.
#[derive(Debug, Clone)]
pub struct TimelineEngine {
    state: Project,
    undo_stack: Vec<Project>,
    redo_stack: Vec<Project>,
}

impl TimelineEngine {
    pub fn new(project: Project) -> Self {
        Self {
            state: project,
            undo_stack: Vec::new(),
            redo_stack: Vec::new(),
        }
    }

    pub fn project(&self) -> &Project {
        &self.state
    }

    pub fn into_project(self) -> Project {
        self.state
    }

    pub fn can_undo(&self) -> bool {
        !self.undo_stack.is_empty()
    }

    pub fn can_redo(&self) -> bool {
        !self.redo_stack.is_empty()
    }

    pub fn apply(&mut self, action: TimelineAction) {
        self.undo_stack.push(self.state.clone());
        self.redo_stack.clear();

        match action {
            TimelineAction::DeleteWords(ids) => {
                let id_set: HashSet<String> = ids.into_iter().collect();
                for seg in &mut self.state.transcript.segments {
                    for w in &mut seg.words {
                        if id_set.contains(&w.id) {
                            w.deleted = true;
                        }
                    }
                }
            }
            TimelineAction::RestoreWords(ids) => {
                let id_set: HashSet<String> = ids.into_iter().collect();
                for seg in &mut self.state.transcript.segments {
                    for w in &mut seg.words {
                        if id_set.contains(&w.id) {
                            w.deleted = false;
                        }
                    }
                }
            }
            TimelineAction::SetCaptionStyle(style_id) => {
                self.state.caption_style_id = style_id;
            }
            TimelineAction::DetectFillers => {
                detect_fillers(&mut self.state.transcript);
            }
            TimelineAction::SetCrossfadeMs(ms) => {
                self.state.magic_config.crossfade_ms = ms;
            }
        }
    }

    pub fn undo(&mut self) -> bool {
        if let Some(prev) = self.undo_stack.pop() {
            let current = std::mem::replace(&mut self.state, prev);
            self.redo_stack.push(current);
            true
        } else {
            false
        }
    }

    pub fn redo(&mut self) -> bool {
        if let Some(next) = self.redo_stack.pop() {
            let current = std::mem::replace(&mut self.state, next);
            self.undo_stack.push(current);
            true
        } else {
            false
        }
    }

    /// Deterministically compute active (kept) source ranges after transcript ripple cuts.
    pub fn active_ranges(&self) -> Vec<TimeRange> {
        let mut ranges: Vec<TimeRange> = Vec::new();
        for seg in &self.state.transcript.segments {
            for w in &seg.words {
                if w.deleted {
                    continue;
                }
                if let Some(last) = ranges.last_mut() {
                    if w.start_ms <= last.end_ms + self.state.magic_config.crossfade_ms {
                        last.end_ms = last.end_ms.max(w.end_ms);
                        continue;
                    }
                }
                ranges.push(TimeRange {
                    start_ms: w.start_ms,
                    end_ms: w.end_ms,
                });
            }
        }
        ranges
    }
}

/// Trim silences longer than `min_pause_ms` from VAD speech segments while keeping breath padding.
pub fn trim_silences(
    vad_speech: &[TimeRange],
    min_pause_ms: u64,
    padding_ms: u64,
    total_duration_ms: u64,
) -> Vec<TimeRange> {
    if vad_speech.is_empty() {
        return Vec::new();
    }

    let mut sorted = vad_speech.to_vec();
    sorted.sort_by_key(|r| r.start_ms);

    let mut kept: Vec<TimeRange> = Vec::new();
    for seg in sorted {
        let padded_start = seg.start_ms.saturating_sub(padding_ms);
        let padded_end = (seg.end_ms + padding_ms).min(total_duration_ms);
        if let Some(last) = kept.last_mut() {
            if padded_start <= last.end_ms || (padded_start - last.end_ms) < min_pause_ms {
                last.end_ms = last.end_ms.max(padded_end);
                continue;
            }
        }
        kept.push(TimeRange {
            start_ms: padded_start,
            end_ms: padded_end,
        });
    }
    kept
}

fn normalize_word(text: &str) -> String {
    text.trim_matches(|c: char| !c.is_alphanumeric())
        .to_lowercase()
}

fn single_word_fillers(lang: Language) -> &'static [&'static str] {
    match lang {
        Language::Lv => &["nu", "ēē", "mm", "eh", "em", "hmm"],
        Language::En => &["um", "uh", "erm", "like", "hmm"],
        Language::Ru => &["ээ", "ну", "типа", "короче", "мм", "эм"],
        Language::Auto => &[
            "nu",
            "ēē",
            "mm",
            "eh",
            "em",
            "hmm",
            "um",
            "uh",
            "erm",
            "like",
            "ээ",
            "ну",
            "типа",
            "короче",
            "мм",
            "эм",
        ],
    }
}

fn bigram_fillers(lang: Language) -> &'static [(&'static str, &'static str)] {
    match lang {
        Language::Lv => &[("tā", "kā"), ("nu", "jā")],
        Language::En => &[("you", "know"), ("i", "mean")],
        Language::Ru => &[("как", "бы")],
        Language::Auto => &[("tā", "kā"), ("nu", "jā"), ("you", "know"), ("как", "бы")],
    }
}

/// Flag filler words in-place for Latvian, English, and Russian transcripts.
pub fn detect_fillers(transcript: &mut Transcript) -> usize {
    let singles = single_word_fillers(transcript.language);
    let bigrams = bigram_fillers(transcript.language);
    let mut flagged = 0usize;

    for seg in &mut transcript.segments {
        let normalized: Vec<String> = seg.words.iter().map(|w| normalize_word(&w.text)).collect();
        let mut marks = vec![false; seg.words.len()];

        for (i, tok) in normalized.iter().enumerate() {
            if singles.contains(&tok.as_str()) {
                marks[i] = true;
            }
            if i + 1 < normalized.len() {
                let pair = (normalized[i].as_str(), normalized[i + 1].as_str());
                if bigrams.contains(&pair) {
                    marks[i] = true;
                    marks[i + 1] = true;
                }
            }
        }

        for (w, is_filler) in seg.words.iter_mut().zip(marks) {
            if is_filler && !w.is_filler {
                w.is_filler = true;
                flagged += 1;
            }
        }
    }

    flagged
}

#[cfg(test)]
mod tests {
    use super::*;
    use ocap_schema::{TranscriptSegment, WordToken};

    fn word(id: &str, text: &str, start_ms: u64, end_ms: u64) -> WordToken {
        WordToken {
            id: id.to_string(),
            text: text.to_string(),
            start_ms,
            end_ms,
            confidence: 0.95,
            deleted: false,
            is_filler: false,
            emphasis: false,
        }
    }

    #[test]
    fn ripple_delete_and_undo_redo() {
        let mut project = Project::new("Edit Test", Language::En);
        project.transcript.segments.push(TranscriptSegment {
            id: "s1".to_string(),
            speaker: None,
            start_ms: 0,
            end_ms: 2000,
            words: vec![
                word("w1", "Hello", 0, 400),
                word("w2", "um", 400, 900),
                word("w3", "world", 900, 1500),
            ],
        });

        let mut engine = TimelineEngine::new(project);
        assert_eq!(
            engine.active_ranges(),
            vec![TimeRange {
                start_ms: 0,
                end_ms: 1500
            }]
        );

        engine.apply(TimelineAction::DeleteWords(vec!["w2".to_string()]));
        assert_eq!(
            engine.active_ranges(),
            vec![
                TimeRange {
                    start_ms: 0,
                    end_ms: 400
                },
                TimeRange {
                    start_ms: 900,
                    end_ms: 1500
                }
            ]
        );

        assert!(engine.undo());
        assert_eq!(
            engine.active_ranges(),
            vec![TimeRange {
                start_ms: 0,
                end_ms: 1500
            }]
        );

        assert!(engine.redo());
        assert_eq!(engine.active_ranges().len(), 2);
    }

    #[test]
    fn detects_fillers_across_lv_en_ru() {
        let mut lv = Transcript {
            language: Language::Lv,
            model_id: "lv".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: None,
                start_ms: 0,
                end_ms: 1000,
                words: vec![
                    word("1", "Nu", 0, 200),
                    word("2", "mēs", 200, 400),
                    word("3", "tā", 400, 600),
                    word("4", "kā", 600, 800),
                    word("5", "ejam", 800, 1000),
                ],
            }],
        };
        assert_eq!(detect_fillers(&mut lv), 3);
        assert!(lv.segments[0].words[0].is_filler);
        assert!(lv.segments[0].words[2].is_filler);
        assert!(lv.segments[0].words[3].is_filler);

        let mut ru = Transcript {
            language: Language::Ru,
            model_id: "ru".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: None,
                start_ms: 0,
                end_ms: 1000,
                words: vec![
                    word("1", "Ээ,", 0, 200),
                    word("2", "это", 200, 400),
                    word("3", "как", 400, 600),
                    word("4", "бы", 600, 800),
                    word("5", "тест", 800, 1000),
                ],
            }],
        };
        assert_eq!(detect_fillers(&mut ru), 3);

        let mut en = Transcript {
            language: Language::En,
            model_id: "en".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: None,
                start_ms: 0,
                end_ms: 1000,
                words: vec![
                    word("1", "Um,", 0, 200),
                    word("2", "you", 200, 400),
                    word("3", "know", 400, 600),
                    word("4", "great", 600, 1000),
                ],
            }],
        };
        assert_eq!(detect_fillers(&mut en), 3);
    }

    #[test]
    fn silence_trimmer_keeps_padding_and_drops_long_gaps() {
        let speech = vec![
            TimeRange {
                start_ms: 500,
                end_ms: 1500,
            },
            TimeRange {
                start_ms: 1700,
                end_ms: 2500,
            },
            TimeRange {
                start_ms: 4000,
                end_ms: 5000,
            },
        ];
        let trimmed = trim_silences(&speech, 450, 80, 6000);
        assert_eq!(
            trimmed,
            vec![
                TimeRange {
                    start_ms: 420,
                    end_ms: 2580
                },
                TimeRange {
                    start_ms: 3920,
                    end_ms: 5080
                },
            ]
        );
    }
}
