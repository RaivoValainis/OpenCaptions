import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/rust_bridge.dart';

class TranscriptWord {
  const TranscriptWord({
    required this.id,
    required this.text,
    required this.startMs,
    required this.endMs,
    this.deleted = false,
    this.isFiller = false,
    this.emphasis = false,
  });

  final String id;
  final String text;
  final int startMs;
  final int endMs;
  final bool deleted;
  final bool isFiller;
  final bool emphasis;

  TranscriptWord copyWith({bool? deleted, bool? isFiller, bool? emphasis}) {
    return TranscriptWord(
      id: id,
      text: text,
      startMs: startMs,
      endMs: endMs,
      deleted: deleted ?? this.deleted,
      isFiller: isFiller ?? this.isFiller,
      emphasis: emphasis ?? this.emphasis,
    );
  }

  Map<String, dynamic> toSchemaMap() => {
        'id': id,
        'text': text,
        'start_ms': startMs,
        'end_ms': endMs,
        'confidence': 0.98,
        'deleted': deleted,
        'is_filler': isFiller,
        'emphasis': emphasis,
      };
}

class ViralTemplateSpec {
  const ViralTemplateSpec({
    required this.id,
    required this.name,
    required this.summary,
    required this.uppercase,
    required this.activeHex,
    required this.baseHex,
    required this.pillBgHex,
    required this.behindSubject,
    required this.fontScale,
  });

  final String id;
  final String name;
  final String summary;
  final bool uppercase;
  final int activeHex;
  final int baseHex;
  final int? pillBgHex;
  final bool behindSubject;
  final double fontScale;
}

const List<ViralTemplateSpec> kViralTemplates = [
  ViralTemplateSpec(
    id: 'hormozi-pop',
    name: 'Hormozi Pop',
    summary: 'Bold uppercase with punchy active word scale',
    uppercase: true,
    activeHex: 0xFFFFE600,
    baseHex: 0xFFF3EFEA,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 1.0,
  ),
  ViralTemplateSpec(
    id: 'karaoke-pill',
    name: 'Karaoke Pill',
    summary: 'Warm vermilion pill tracking each spoken word',
    uppercase: false,
    activeHex: 0xFF160900,
    baseHex: 0xFFF3EFEA,
    pillBgHex: 0xFFE85D04,
    behindSubject: false,
    fontScale: 0.92,
  ),
  ViralTemplateSpec(
    id: 'minimal-editorial',
    name: 'Minimal Editorial',
    summary: 'Clean restrained captions for storytelling',
    uppercase: false,
    activeHex: 0xFFF3EFEA,
    baseHex: 0xFFB0A69B,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 0.78,
  ),
  ViralTemplateSpec(
    id: 'behind-subject',
    name: 'Behind Subject',
    summary: 'Layered behind the cutout speaker matte',
    uppercase: true,
    activeHex: 0xFFFF5A36,
    baseHex: 0xFFF3EFEA,
    pillBgHex: null,
    behindSubject: true,
    fontScale: 1.18,
  ),
  ViralTemplateSpec(
    id: 'bilingual-dual',
    name: 'Bilingual Dual',
    summary: 'Stacked primary + translated subtitle track',
    uppercase: false,
    activeHex: 0xFFFFD166,
    baseHex: 0xFFF3EFEA,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 0.84,
  ),
];

enum EyeContactMode { off, shaderWarp, neuralDesktop }

class MagicSettings {
  const MagicSettings({
    this.silenceTrim = true,
    this.denoise = true,
    this.autoZoom = true,
    this.subjectCutout = false,
    this.eyeContact = EyeContactMode.shaderWarp,
  });

  final bool silenceTrim;
  final bool denoise;
  final bool autoZoom;
  final bool subjectCutout;
  final EyeContactMode eyeContact;

  MagicSettings copyWith({
    bool? silenceTrim,
    bool? denoise,
    bool? autoZoom,
    bool? subjectCutout,
    EyeContactMode? eyeContact,
  }) {
    return MagicSettings(
      silenceTrim: silenceTrim ?? this.silenceTrim,
      denoise: denoise ?? this.denoise,
      autoZoom: autoZoom ?? this.autoZoom,
      subjectCutout: subjectCutout ?? this.subjectCutout,
      eyeContact: eyeContact ?? this.eyeContact,
    );
  }
}

List<TranscriptWord> _seedWords(String lang) {
  switch (lang) {
    case 'en':
      return const [
        TranscriptWord(id: 'w1', text: 'Edit', startMs: 0, endMs: 420, emphasis: true),
        TranscriptWord(id: 'w2', text: 'talking-head', startMs: 420, endMs: 980),
        TranscriptWord(id: 'w3', text: 'um', startMs: 980, endMs: 1280, isFiller: true),
        TranscriptWord(id: 'w4', text: 'video', startMs: 1280, endMs: 1700),
        TranscriptWord(id: 'w5', text: 'like', startMs: 1700, endMs: 2020, isFiller: true),
        TranscriptWord(id: 'w6', text: 'plain', startMs: 2020, endMs: 2450),
        TranscriptWord(id: 'w7', text: 'text.', startMs: 2450, endMs: 3000, emphasis: true),
      ];
    case 'ru':
      return const [
        TranscriptWord(id: 'w1', text: 'Монтируйте', startMs: 0, endMs: 650, emphasis: true),
        TranscriptWord(id: 'w2', text: 'видео', startMs: 650, endMs: 1050),
        TranscriptWord(id: 'w3', text: 'ээ', startMs: 1050, endMs: 1380, isFiller: true),
        TranscriptWord(id: 'w4', text: 'как', startMs: 1380, endMs: 1650),
        TranscriptWord(id: 'w5', text: 'текст,', startMs: 1650, endMs: 2150),
        TranscriptWord(id: 'w6', text: 'ну', startMs: 2150, endMs: 2400, isFiller: true),
        TranscriptWord(id: 'w7', text: 'локально!', startMs: 2400, endMs: 3000, emphasis: true),
      ];
    default:
      return const [
        TranscriptWord(id: 'w1', text: 'Sveiki,', startMs: 0, endMs: 520, emphasis: true),
        TranscriptWord(id: 'w2', text: 'šodien', startMs: 520, endMs: 920),
        TranscriptWord(id: 'w3', text: 'ēē', startMs: 920, endMs: 1250, isFiller: true),
        TranscriptWord(id: 'w4', text: 'montējam', startMs: 1250, endMs: 1850),
        TranscriptWord(id: 'w5', text: 'ātri', startMs: 1850, endMs: 2250, emphasis: true),
        TranscriptWord(id: 'w6', text: 'un', startMs: 2250, endMs: 2480),
        TranscriptWord(id: 'w7', text: 'bezmaksas!', startMs: 2480, endMs: 3000, emphasis: true),
      ];
  }
}

class EditorState {
  const EditorState({
    required this.language,
    required this.words,
    required this.templateId,
    required this.playheadMs,
    required this.timelineZoom,
    required this.magic,
    required this.teleprompterOpen,
    required this.teleprompterPlaying,
    required this.teleprompterMirrored,
    required this.teleprompterWpm,
    required this.uppercaseOverride,
    required this.canUndo,
    required this.canRedo,
    required this.isNativeFfi,
  });

  final String language;
  final List<TranscriptWord> words;
  final String templateId;
  final int playheadMs;
  final double timelineZoom;
  final MagicSettings magic;
  final bool teleprompterOpen;
  final bool teleprompterPlaying;
  final bool teleprompterMirrored;
  final double teleprompterWpm;
  final bool? uppercaseOverride;
  final bool canUndo;
  final bool canRedo;
  final bool isNativeFfi;

  int get totalDurationMs => words.isEmpty ? 3000 : words.last.endMs;

  ViralTemplateSpec get activeTemplate => kViralTemplates.firstWhere(
        (t) => t.id == templateId,
        orElse: () => kViralTemplates.first,
      );

  bool get effectiveUppercase => uppercaseOverride ?? activeTemplate.uppercase;

  String get activeModelLabel {
    switch (language) {
      case 'en':
        return 'parakeet-tdt-0.6b-v2';
      case 'ru':
        return 'gigaam-v3-e2e-rnnt';
      case 'auto':
        return 'whisper-large-v3-turbo';
      default:
        return 'whisper-large-v3-lv-late-cv19';
    }
  }

  String get bilingualSubtitle => language == 'lv'
      ? 'Hello, today we edit fast and free!'
      : 'Sveiki, šodien montējam ātri un lokāli!';

  List<TranscriptWord> get activeWords => words.where((w) => !w.deleted).toList();

  TranscriptWord? get wordAtPlayhead {
    final active = activeWords;
    if (active.isEmpty) return null;
    for (final w in active) {
      if (playheadMs >= w.startMs && playheadMs <= w.endMs) return w;
    }
    return active.first;
  }

  EditorState copyWith({
    String? language,
    List<TranscriptWord>? words,
    String? templateId,
    int? playheadMs,
    double? timelineZoom,
    MagicSettings? magic,
    bool? teleprompterOpen,
    bool? teleprompterPlaying,
    bool? teleprompterMirrored,
    double? teleprompterWpm,
    bool? uppercaseOverride,
    bool clearUppercaseOverride = false,
    bool? canUndo,
    bool? canRedo,
  }) {
    return EditorState(
      language: language ?? this.language,
      words: words ?? this.words,
      templateId: templateId ?? this.templateId,
      playheadMs: playheadMs ?? this.playheadMs,
      timelineZoom: timelineZoom ?? this.timelineZoom,
      magic: magic ?? this.magic,
      teleprompterOpen: teleprompterOpen ?? this.teleprompterOpen,
      teleprompterPlaying: teleprompterPlaying ?? this.teleprompterPlaying,
      teleprompterMirrored: teleprompterMirrored ?? this.teleprompterMirrored,
      teleprompterWpm: teleprompterWpm ?? this.teleprompterWpm,
      uppercaseOverride:
          clearUppercaseOverride ? null : (uppercaseOverride ?? this.uppercaseOverride),
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isNativeFfi: isNativeFfi,
    );
  }
}

final ocapBridgeProvider = Provider<OcapRustBridge>((ref) {
  return NativeOcapBridge.createDefault();
});

final editorControllerProvider =
    StateNotifierProvider<EditorController, EditorState>((ref) {
  return EditorController(ref.watch(ocapBridgeProvider));
});

class EditorController extends StateNotifier<EditorState> {
  EditorController(this._bridge)
      : super(
          EditorState(
            language: 'lv',
            words: _seedWords('lv'),
            templateId: 'hormozi-pop',
            playheadMs: 650,
            timelineZoom: 1.0,
            magic: const MagicSettings(),
            teleprompterOpen: false,
            teleprompterPlaying: false,
            teleprompterMirrored: false,
            teleprompterWpm: 145,
            uppercaseOverride: null,
            canUndo: false,
            canRedo: false,
            isNativeFfi: _bridge.isNative,
          ),
        );

  final OcapRustBridge _bridge;
  final List<List<TranscriptWord>> _undoStack = [];
  final List<List<TranscriptWord>> _redoStack = [];

  void _pushHistory(List<TranscriptWord> nextWords) {
    _undoStack.add(List<TranscriptWord>.from(state.words));
    _redoStack.clear();
    state = state.copyWith(
      words: nextWords,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void toggleWordDeleted(String id) {
    final next = state.words
        .map((w) => w.id == id ? w.copyWith(deleted: !w.deleted) : w)
        .toList();
    _pushHistory(next);
  }

  void removeAllFillers() {
    final hasAny = state.words.any((w) => w.isFiller && !w.deleted);
    if (!hasAny) return;
    final next = state.words
        .map((w) => w.isFiller ? w.copyWith(deleted: true) : w)
        .toList();
    _pushHistory(next);
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(List<TranscriptWord>.from(state.words));
    final prev = _undoStack.removeLast();
    state = state.copyWith(
      words: prev,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(List<TranscriptWord>.from(state.words));
    final next = _redoStack.removeLast();
    state = state.copyWith(
      words: next,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void setLanguage(String lang) {
    _undoStack.clear();
    _redoStack.clear();
    state = state.copyWith(
      language: lang,
      words: _seedWords(lang),
      playheadMs: 650,
      canUndo: false,
      canRedo: false,
    );
  }

  void setTemplate(String id) {
    state = state.copyWith(templateId: id, clearUppercaseOverride: true);
  }

  void toggleUppercaseOverride() {
    state = state.copyWith(uppercaseOverride: !state.effectiveUppercase);
  }

  void scrubTo(int ms) {
    state = state.copyWith(playheadMs: ms.clamp(0, state.totalDurationMs));
  }

  void setTimelineZoom(double zoom) {
    state = state.copyWith(timelineZoom: zoom.clamp(1.0, 4.0));
  }

  void updateMagic(MagicSettings magic) {
    state = state.copyWith(magic: magic);
  }

  void toggleTeleprompter() {
    state = state.copyWith(
      teleprompterOpen: !state.teleprompterOpen,
      teleprompterPlaying: false,
    );
  }

  void setTeleprompterPlaying(bool playing) {
    state = state.copyWith(teleprompterPlaying: playing);
  }

  void setTeleprompterMirrored(bool mirrored) {
    state = state.copyWith(teleprompterMirrored: mirrored);
  }

  void setTeleprompterWpm(double wpm) {
    state = state.copyWith(teleprompterWpm: wpm.clamp(80, 240));
  }

  String _formatSrt(int ms) {
    final h = (ms ~/ 3600000).toString().padLeft(2, '0');
    final m = ((ms % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final s = ((ms % 60000) ~/ 1000).toString().padLeft(2, '0');
    final rem = (ms % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$rem';
  }

  String buildProjectJson() {
    return jsonEncode({
      'schema_version': '1.0.0',
      'id': 'studio-demo',
      'name': 'OpenCaptions Demo',
      'canvas': {'width': 1080, 'height': 1920, 'fps': 30.0},
      'primary_language': state.language,
      'media_assets': [],
      'tracks': [],
      'transcript': {
        'language': state.language,
        'model_id': state.activeModelLabel,
        'segments': [
          {
            'id': 's1',
            'speaker': 'Speaker 1',
            'start_ms': 0,
            'end_ms': state.totalDurationMs,
            'words': state.words.map((w) => w.toSchemaMap()).toList(),
          }
        ],
      },
      'translations': {},
      'caption_style_id': state.templateId,
      'magic_config': {
        'silence_trim_enabled': state.magic.silenceTrim,
        'min_pause_ms': 450,
        'pause_padding_ms': 80,
        'crossfade_ms': 20,
        'denoise_enabled': state.magic.denoise,
        'target_lufs': -14.0,
        'auto_zoom_enabled': state.magic.autoZoom,
        'auto_zoom_intensity': 0.35,
        'subject_cutout_enabled': state.magic.subjectCutout,
        'eye_contact_tier': state.magic.eyeContact == EyeContactMode.off
            ? 'off'
            : (state.magic.eyeContact == EyeContactMode.shaderWarp
                ? 'shader_warp'
                : 'neural_desktop'),
      },
    });
  }

  String exportSrt() {
    final projectJson = buildProjectJson();
    if (_bridge.isNative) {
      return _bridge.exportSrtJson(projectJson);
    }
    final active = state.activeWords;
    if (active.isEmpty) return '';
    return '1\n${_formatSrt(active.first.startMs)} --> ${_formatSrt(active.last.endMs)}\n${active.map((w) => w.text).join(' ')}\n';
  }
}
