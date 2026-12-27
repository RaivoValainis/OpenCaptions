/// Typed bridge interface mirroring `crates/ocap-ffi/src/lib.rs`.
/// Milestone 4 replaces [StubOcapRustBridge] with generated `flutter_rust_bridge` v2 bindings.
abstract class OcapRustBridge {
  Future<String> createProjectJson({
    required String name,
    required String languageCode,
  });

  Future<String> listModelsJson();

  Future<String> deleteWordsJson({
    required String projectJson,
    required List<String> wordIds,
  });

  Future<String> evaluateCaptionFrameJson({
    required String projectJson,
    required String templateJson,
    required int timeMs,
  });

  Future<String> exportSrtFromProjectJson(String projectJson);
}

class ModelPackInfo {
  const ModelPackInfo({
    required this.id,
    required this.title,
    required this.languages,
    required this.runtime,
    required this.sizeLabel,
    required this.role,
  });

  final String id;
  final String title;
  final String languages;
  final String runtime;
  final String sizeLabel;
  final String role;
}

const List<ModelPackInfo> kDefaultModelPacks = [
  ModelPackInfo(
    id: 'whisper-large-v3-lv-late-cv19',
    title: 'Whisper Large v3 Latvian (AiLab CV19)',
    languages: 'LV',
    runtime: 'whisper.cpp (GGML Q5_K)',
    sizeLabel: '1,050 MB',
    role: 'ASR (3.2–4.8% clean WER)',
  ),
  ModelPackInfo(
    id: 'parakeet-tdt-0.6b-v2',
    title: 'NVIDIA Parakeet TDT 0.6B v2',
    languages: 'EN',
    runtime: 'sherpa-onnx (INT8)',
    sizeLabel: '480 MB',
    role: 'ASR (fast + native word durations)',
  ),
  ModelPackInfo(
    id: 'gigaam-v3-e2e-rnnt',
    title: 'SberDevices GigaAM v3 E2E RNN-T',
    languages: 'RU',
    runtime: 'sherpa-onnx (INT8)',
    sizeLabel: '230 MB',
    role: 'ASR (punctuation & casing)',
  ),
  ModelPackInfo(
    id: 'whisper-large-v3-turbo',
    title: 'Whisper Large v3 Turbo',
    languages: 'LV+EN+RU',
    runtime: 'whisper.cpp (GGML Q5_K)',
    sizeLabel: '550 MB',
    role: 'Code-switching fallback',
  ),
  ModelPackInfo(
    id: 'translategemma-4b-q4km',
    title: 'TranslateGemma 4B',
    languages: 'LV ↔ EN ↔ RU',
    runtime: 'llama.cpp (Q4_K_M)',
    sizeLabel: '2,450 MB',
    role: 'Primary translation (>= 6 GB RAM)',
  ),
  ModelPackInfo(
    id: 'nllb-200-distilled-600m-int8',
    title: 'Distilled NLLB-200 600M',
    languages: 'LV ↔ EN ↔ RU',
    runtime: 'ONNX Runtime (INT8)',
    sizeLabel: '420 MB',
    role: 'Low-RAM translation fallback',
  ),
];
