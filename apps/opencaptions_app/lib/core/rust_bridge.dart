import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io' show Platform;
import 'package:ffi/ffi.dart';

/// Unified interface mirroring `crates/ocap-ffi/src/lib.rs` C-ABI exports.
abstract class OcapRustBridge {
  bool get isNative;

  String createProjectJson({required String name, required String languageCode});
  String listModelsJson();
  String modelStoreStatusJson(String storeRoot);
  String downloadModelJson(String storeRoot, String modelId);
  String removeModelJson(String storeRoot, String modelId);
  String deleteWordsJson(String projectJson, List<String> wordIds);
  String detectFillersJson(String projectJson);
  String evaluateCaptionFrameJson({
    required String projectJson,
    required String templateJson,
    required int timeMs,
  });
  String exportSrtJson(String projectJson);
  String exportAssJson(String projectJson, String templateJson);
}

typedef _CStr0Native = ffi.Pointer<Utf8> Function();
typedef _CStr0Dart = ffi.Pointer<Utf8> Function();

typedef _CStr1Native = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _CStr1Dart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _CStr2Native = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);
typedef _CStr2Dart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _CStr2U64Native = ffi.Pointer<Utf8> Function(
    ffi.Pointer<Utf8>, ffi.Pointer<Utf8>, ffi.Uint64);
typedef _CStr2U64Dart = ffi.Pointer<Utf8> Function(
    ffi.Pointer<Utf8>, ffi.Pointer<Utf8>, int);

typedef _FreeNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _FreeDart = void Function(ffi.Pointer<Utf8>);

/// Real `dart:ffi` bridge connected directly to the compiled Rust `ocap_ffi` library.
class NativeOcapBridge implements OcapRustBridge {
  NativeOcapBridge._(ffi.DynamicLibrary lib)
      : _createProject =
            lib.lookupFunction<_CStr2Native, _CStr2Dart>('ocap_create_project_json'),
        _listModels =
            lib.lookupFunction<_CStr0Native, _CStr0Dart>('ocap_list_models_json'),
        _modelStoreStatus =
            lib.lookupFunction<_CStr1Native, _CStr1Dart>('ocap_model_store_status_json'),
        _downloadModel =
            lib.lookupFunction<_CStr2Native, _CStr2Dart>('ocap_download_model_json'),
        _removeModel =
            lib.lookupFunction<_CStr2Native, _CStr2Dart>('ocap_remove_model_json'),
        _deleteWords =
            lib.lookupFunction<_CStr2Native, _CStr2Dart>('ocap_delete_words_json'),
        _detectFillers =
            lib.lookupFunction<_CStr1Native, _CStr1Dart>('ocap_detect_fillers_json'),
        _evaluateCaptionFrame = lib.lookupFunction<_CStr2U64Native, _CStr2U64Dart>(
            'ocap_evaluate_caption_frame_json'),
        _exportSrt =
            lib.lookupFunction<_CStr1Native, _CStr1Dart>('ocap_export_srt_json'),
        _exportAss =
            lib.lookupFunction<_CStr2Native, _CStr2Dart>('ocap_export_ass_json'),
        _freeString =
            lib.lookupFunction<_FreeNative, _FreeDart>('ocap_free_string');

  final _CStr2Dart _createProject;
  final _CStr0Dart _listModels;
  final _CStr1Dart _modelStoreStatus;
  final _CStr2Dart _downloadModel;
  final _CStr2Dart _removeModel;
  final _CStr2Dart _deleteWords;
  final _CStr1Dart _detectFillers;
  final _CStr2U64Dart _evaluateCaptionFrame;
  final _CStr1Dart _exportSrt;
  final _CStr2Dart _exportAss;
  final _FreeDart _freeString;

  /// Attempt to load `ocap_ffi` from an explicit path or the platform default.
  static NativeOcapBridge? tryLoad({String? libraryPath}) {
    try {
      if (libraryPath != null) {
        return NativeOcapBridge._(ffi.DynamicLibrary.open(libraryPath));
      }
      if (Platform.isIOS) {
        return NativeOcapBridge._(ffi.DynamicLibrary.process());
      }
      if (Platform.isWindows) {
        return NativeOcapBridge._(ffi.DynamicLibrary.open('ocap_ffi.dll'));
      }
      if (Platform.isMacOS) {
        return NativeOcapBridge._(ffi.DynamicLibrary.open('libocap_ffi.dylib'));
      }
      return NativeOcapBridge._(ffi.DynamicLibrary.open('libocap_ffi.so'));
    } catch (_) {
      return null;
    }
  }

  /// Prefer native Rust FFI whenever available, falling back cleanly for headless tests.
  static OcapRustBridge createDefault({String? libraryPath}) {
    return tryLoad(libraryPath: libraryPath) ?? FallbackOcapBridge();
  }

  @override
  bool get isNative => true;

  String _unwrap(ffi.Pointer<Utf8> ptr) {
    final raw = ptr.toDartString();
    _freeString(ptr);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] == true) {
      return decoded['data'] as String;
    }
    throw StateError(decoded['error']?.toString() ?? 'unknown ocap_ffi error');
  }

  String _call1(_CStr1Dart fn, String a) {
    final pa = a.toNativeUtf8();
    try {
      return _unwrap(fn(pa));
    } finally {
      malloc.free(pa);
    }
  }

  String _call2(_CStr2Dart fn, String a, String b) {
    final pa = a.toNativeUtf8();
    final pb = b.toNativeUtf8();
    try {
      return _unwrap(fn(pa, pb));
    } finally {
      malloc.free(pa);
      malloc.free(pb);
    }
  }

  @override
  String createProjectJson({required String name, required String languageCode}) =>
      _call2(_createProject, name, languageCode);

  @override
  String listModelsJson() => _unwrap(_listModels());

  @override
  String modelStoreStatusJson(String storeRoot) => _call1(_modelStoreStatus, storeRoot);

  @override
  String downloadModelJson(String storeRoot, String modelId) =>
      _call2(_downloadModel, storeRoot, modelId);

  @override
  String removeModelJson(String storeRoot, String modelId) =>
      _call2(_removeModel, storeRoot, modelId);

  @override
  String deleteWordsJson(String projectJson, List<String> wordIds) =>
      _call2(_deleteWords, projectJson, jsonEncode(wordIds));

  @override
  String detectFillersJson(String projectJson) => _call1(_detectFillers, projectJson);

  @override
  String evaluateCaptionFrameJson({
    required String projectJson,
    required String templateJson,
    required int timeMs,
  }) {
    final pa = projectJson.toNativeUtf8();
    final pb = templateJson.toNativeUtf8();
    try {
      return _unwrap(_evaluateCaptionFrame(pa, pb, timeMs));
    } finally {
      malloc.free(pa);
      malloc.free(pb);
    }
  }

  @override
  String exportSrtJson(String projectJson) => _call1(_exportSrt, projectJson);

  @override
  String exportAssJson(String projectJson, String templateJson) =>
      _call2(_exportAss, projectJson, templateJson);
}

/// Pure-Dart fallback used when `ocap_ffi` isn't loaded (e.g., headless widget tests).
class FallbackOcapBridge implements OcapRustBridge {
  @override
  bool get isNative => false;

  @override
  String createProjectJson({required String name, required String languageCode}) =>
      jsonEncode({
        'schema_version': '1.0.0',
        'id': 'fallback',
        'name': name,
        'primary_language': languageCode,
      });

  @override
  String listModelsJson() => jsonEncode(
        kDefaultModelPacks
            .map((m) => {
                  'id': m.id,
                  'display_name': m.title,
                  'languages': [m.languages],
                  'size_mb': m.sizeMb,
                })
            .toList(),
      );

  @override
  String modelStoreStatusJson(String storeRoot) => jsonEncode([]);

  @override
  String downloadModelJson(String storeRoot, String modelId) =>
      throw UnsupportedError('native ocap_ffi library required for downloads');

  @override
  String removeModelJson(String storeRoot, String modelId) =>
      jsonEncode({'model_id': modelId, 'removed': false});

  @override
  String deleteWordsJson(String projectJson, List<String> wordIds) => projectJson;

  @override
  String detectFillersJson(String projectJson) =>
      jsonEncode({'flagged_count': 0, 'project': jsonDecode(projectJson)});

  @override
  String evaluateCaptionFrameJson({
    required String projectJson,
    required String templateJson,
    required int timeMs,
  }) =>
      'null';

  @override
  String exportSrtJson(String projectJson) => '';

  @override
  String exportAssJson(String projectJson, String templateJson) => '';
}

class ModelPackInfo {
  const ModelPackInfo({
    required this.id,
    required this.title,
    required this.languages,
    required this.runtime,
    required this.sizeLabel,
    required this.sizeMb,
    required this.role,
    required this.license,
  });

  final String id;
  final String title;
  final String languages;
  final String runtime;
  final String sizeLabel;
  final int sizeMb;
  final String role;
  final String license;
}

const List<ModelPackInfo> kDefaultModelPacks = [
  ModelPackInfo(
    id: 'whisper-large-v3-lv-late-cv19',
    title: 'Whisper Large v3 Latvian (AiLab CV19)',
    languages: 'LV',
    runtime: 'whisper.cpp · GGML Q4_K',
    sizeLabel: '850 MB',
    sizeMb: 850,
    role: 'ASR · 3.2–4.8% clean WER',
    license: 'Apache-2.0',
  ),
  ModelPackInfo(
    id: 'parakeet-tdt-0.6b-v2',
    title: 'NVIDIA Parakeet TDT 0.6B v2',
    languages: 'EN',
    runtime: 'sherpa-onnx · INT8',
    sizeLabel: '480 MB',
    sizeMb: 480,
    role: 'ASR · native word durations',
    license: 'CC-BY-4.0',
  ),
  ModelPackInfo(
    id: 'gigaam-v3-e2e-rnnt',
    title: 'SberDevices GigaAM v3 E2E RNN-T',
    languages: 'RU',
    runtime: 'sherpa-onnx · INT8 (64-mel)',
    sizeLabel: '230 MB',
    sizeMb: 230,
    role: 'ASR · punctuation & casing',
    license: 'MIT',
  ),
  ModelPackInfo(
    id: 'whisper-large-v3-turbo',
    title: 'Whisper Large v3 Turbo',
    languages: 'AUTO',
    runtime: 'whisper.cpp · GGML Q5_0',
    sizeLabel: '550 MB',
    sizeMb: 550,
    role: 'Code-switching fallback',
    license: 'MIT',
  ),
  ModelPackInfo(
    id: 'translategemma-4b-q4km',
    title: 'TranslateGemma 4B (ungated GGUF)',
    languages: 'LV ↔ EN ↔ RU',
    runtime: 'llama.cpp · Q4_K_M',
    sizeLabel: '2,450 MB',
    sizeMb: 2450,
    role: 'Primary translation (≥ 6 GB RAM)',
    license: 'Gemma Terms',
  ),
  ModelPackInfo(
    id: 'nllb-200-distilled-600m-int8',
    title: 'Distilled NLLB-200 600M',
    languages: 'LV ↔ EN ↔ RU',
    runtime: 'ONNX Runtime · INT8',
    sizeLabel: '420 MB',
    sizeMb: 420,
    role: 'Low-RAM translation fallback',
    license: 'CC-BY-NC-4.0',
  ),
  ModelPackInfo(
    id: 'silero-vad-v6',
    title: 'Silero VAD v6',
    languages: 'ALL',
    runtime: 'ONNX Runtime · FP32',
    sizeLabel: '2 MB',
    sizeMb: 2,
    role: 'Silence trim & teleprompter pacing',
    license: 'MIT',
  ),
  ModelPackInfo(
    id: 'deepfilternet-v3',
    title: 'DeepFilterNet v3',
    languages: 'ALL',
    runtime: 'Rust Native',
    sizeLabel: '8 MB',
    sizeMb: 8,
    role: 'Offline voice isolation',
    license: 'MIT/Apache-2.0',
  ),
  ModelPackInfo(
    id: 'mediapipe-face-landmarker',
    title: 'MediaPipe Face Landmarker',
    languages: 'ALL',
    runtime: 'TFLite FP16',
    sizeLabel: '4 MB',
    sizeMb: 4,
    role: 'Auto-zoom & iris gaze warp',
    license: 'Apache-2.0',
  ),
  ModelPackInfo(
    id: 'modnet-cutout',
    title: 'MODNet Speaker Cutout',
    languages: 'ALL',
    runtime: 'ONNX FP16',
    sizeLabel: '25 MB',
    sizeMb: 25,
    role: 'Behind-subject speaker matte',
    license: 'Apache-2.0',
  ),
];
