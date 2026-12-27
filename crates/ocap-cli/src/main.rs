use anyhow::{Context, Result};
use clap::{Parser, Subcommand};
use ocap_ai::ModelRegistry;
use ocap_schema::{export_srt, CaptionTemplate, Language, Project};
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
    /// Inspect on-device LV/EN/RU AI models
    Models {
        #[command(subcommand)]
        action: ModelsAction,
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

fn main() -> Result<()> {
    let cli = Cli::parse();

    match cli.command {
        Commands::Models {
            action: ModelsAction::List,
        } => {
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
        },
        Commands::Mcp => {
            ocap_mcp::run_stdio_server()?;
        }
    }

    Ok(())
}
