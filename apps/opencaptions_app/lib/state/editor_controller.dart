import 'dart:async';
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
    required this.defaultFont,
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
  final String defaultFont;
}

const List<ViralTemplateSpec> kViralTemplates = [
  ViralTemplateSpec(
    id: 'hormozi-pop',
    name: 'Hormozi Pop',
    summary: 'Heavy uppercase with active punch',
    uppercase: true,
    activeHex: 0xFFFFE042,
    baseHex: 0xFFF4F4F6,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 1.0,
    defaultFont: 'Montserrat',
  ),
  ViralTemplateSpec(
    id: 'karaoke-pill',
    name: 'Karaoke Pill',
    summary: 'Active vermilion pill highlight',
    uppercase: false,
    activeHex: 0xFFFFFFFF,
    baseHex: 0xFFF4F4F6,
    pillBgHex: 0xFFE85D04,
    behindSubject: false,
    fontScale: 0.92,
    defaultFont: 'Inter',
  ),
  ViralTemplateSpec(
    id: 'minimal-editorial',
    name: 'Minimal Editorial',
    summary: 'Quiet lower-third documentary',
    uppercase: false,
    activeHex: 0xFFF4F4F6,
    baseHex: 0xFF9E9EA8,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 0.78,
    defaultFont: 'Manrope',
  ),
  ViralTemplateSpec(
    id: 'behind-subject',
    name: 'Behind Subject',
    summary: 'Placed behind cutout speaker',
    uppercase: true,
    activeHex: 0xFFE85D04,
    baseHex: 0xFFF4F4F6,
    pillBgHex: null,
    behindSubject: true,
    fontScale: 1.24,
    defaultFont: 'Unbounded',
  ),
  ViralTemplateSpec(
    id: 'bilingual-dual',
    name: 'Bilingual Dual',
    summary: 'Primary + translated sub-line',
    uppercase: false,
    activeHex: 0xFFFFD166,
    baseHex: 0xFFF4F4F6,
    pillBgHex: null,
    behindSubject: false,
    fontScale: 0.84,
    defaultFont: 'Rubik',
  ),
];

const List<String> kSupportedFonts = [
  'Montserrat',
  'Rubik',
  'Inter',
  'Unbounded',
  'Manrope',
];

const List<int> kCaptionColorSwatches = [
  0xFFF4F4F6, // Bone White
  0xFFFFE042, // Punch Yellow
  0xFFE85D04, // Vermilion
  0xFF4CC9F0, // Ice Cyan
  0xFF52E5A8, // Mint Signal
  0xFFFFD166, // Warm Amber
];

enum EyeContactMode { off, shaderWarp, neuralDesktop }

enum CanvasAspectRatio { r9x16, r4x5, r1x1, r16x9 }

extension CanvasAspectRatioX on CanvasAspectRatio {
  String get label {
    switch (this) {
      case CanvasAspectRatio.r9x16:
        return '9:16';
      case CanvasAspectRatio.r4x5:
        return '4:5';
      case CanvasAspectRatio.r1x1:
        return '1:1';
      case CanvasAspectRatio.r16x9:
        return '16:9';
    }
  }

  String get resolutionLabel {
    switch (this) {
      case CanvasAspectRatio.r9x16:
        return '1080×1920';
      case CanvasAspectRatio.r4x5:
        return '1080×1350';
      case CanvasAspectRatio.r1x1:
        return '1080×1080';
      case CanvasAspectRatio.r16x9:
        return '1920×1080';
    }
  }

  double get value {
    switch (this) {
      case CanvasAspectRatio.r9x16:
        return 9 / 16;
      case CanvasAspectRatio.r4x5:
        return 4 / 5;
      case CanvasAspectRatio.r1x1:
        return 1.0;
      case CanvasAspectRatio.r16x9:
        return 16 / 9;
    }
  }

  int get width => this == CanvasAspectRatio.r16x9 ? 1920 : 1080;

  int get height {
    switch (this) {
      case CanvasAspectRatio.r9x16:
        return 1920;
      case CanvasAspectRatio.r4x5:
        return 1350;
      case CanvasAspectRatio.r1x1:
        return 1080;
      case CanvasAspectRatio.r16x9:
        return 1080;
    }
  }
}

enum LeftWorkspaceTab { transcript, media, captions, magic, models }

enum InspectorTab { caption, video, audio }

enum TimelineTool { select, razor }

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
        TranscriptWord(id: 'w8', text: 'Every', startMs: 3180, endMs: 3560),
        TranscriptWord(id: 'w9', text: 'cut', startMs: 3560, endMs: 3920, emphasis: true),
        TranscriptWord(id: 'w10', text: 'ripples', startMs: 3920, endMs: 4380),
        TranscriptWord(id: 'w11', text: 'video,', startMs: 4380, endMs: 4820),
        TranscriptWord(id: 'w12', text: 'audio,', startMs: 4820, endMs: 5260),
        TranscriptWord(id: 'w13', text: 'and', startMs: 5260, endMs: 5500),
        TranscriptWord(id: 'w14', text: 'captions', startMs: 5500, endMs: 6040, emphasis: true),
        TranscriptWord(id: 'w15', text: 'on-device.', startMs: 6040, endMs: 6800, emphasis: true),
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
        TranscriptWord(id: 'w8', text: 'Без', startMs: 3200, endMs: 3560),
        TranscriptWord(id: 'w9', text: 'облака,', startMs: 3560, endMs: 4120),
        TranscriptWord(id: 'w10', text: 'подписок', startMs: 4120, endMs: 4780, emphasis: true),
        TranscriptWord(id: 'w11', text: 'и', startMs: 4780, endMs: 4980),
        TranscriptWord(id: 'w12', text: 'ключей', startMs: 4980, endMs: 5600),
        TranscriptWord(id: 'w13', text: 'API.', startMs: 5600, endMs: 6400, emphasis: true),
      ];
    default:
      return const [
        TranscriptWord(id: 'w1', text: 'Sveiki,', startMs: 0, endMs: 520, emphasis: true),
        TranscriptWord(id: 'w2', text: 'šodien', startMs: 520, endMs: 920),
        TranscriptWord(id: 'w3', text: 'ēē', startMs: 920, endMs: 1250, isFiller: true),
        TranscriptWord(id: 'w4', text: 'montējam', startMs: 1250, endMs: 1850),
        TranscriptWord(id: 'w5', text: 'ātri', startMs: 1850, endMs: 2250, emphasis: true),
        TranscriptWord(id: 'w6', text: 'un', startMs: 2250, endMs: 2480),
        TranscriptWord(id: 'w7', text: 'bezmaksas!', startMs: 2480, endMs: 3050, emphasis: true),
        TranscriptWord(id: 'w8', text: 'Katra', startMs: 3240, endMs: 3680),
        TranscriptWord(id: 'w9', text: 'izdzēstā', startMs: 3680, endMs: 4320),
        TranscriptWord(id: 'w10', text: 'frāze', startMs: 4320, endMs: 4780, emphasis: true),
        TranscriptWord(id: 'w11', text: 'uzreiz', startMs: 4780, endMs: 5280),
        TranscriptWord(id: 'w12', text: 'saīsina', startMs: 5280, endMs: 5900),
        TranscriptWord(id: 'w13', text: 'video', startMs: 5900, endMs: 6320, emphasis: true),
        TranscriptWord(id: 'w14', text: 'ierīcē.', startMs: 6320, endMs: 6950, emphasis: true),
      ];
  }
}

class EditorState {
  const EditorState({
    required this.projectName,
    required this.language,
    required this.words,
    required this.templateId,
    required this.playheadMs,
    required this.isPlaying,
    required this.loopEnabled,
    required this.aspectRatio,
    required this.safeZonesVisible,
    required this.timelineZoom,
    required this.snapEnabled,
    required this.activeTool,
    required this.leftTab,
    required this.inspectorTab,
    required this.selectedWordId,
    required this.searchQuery,
    required this.fontFamily,
    required this.fontSizePx,
    required this.positionY,
    required this.activeColorHex,
    required this.bilingualTarget,
    required this.videoScale,
    required this.audioVolumeDb,
    required this.silenceMinPauseMs,
    required this.crossfadeMs,
    required this.trackCaptionVisible,
    required this.trackVideoVisible,
    required this.trackAudioMuted,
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

  final String projectName;
  final String language;
  final List<TranscriptWord> words;
  final String templateId;
  final int playheadMs;
  final bool isPlaying;
  final bool loopEnabled;
  final CanvasAspectRatio aspectRatio;
  final bool safeZonesVisible;
  final double timelineZoom;
  final bool snapEnabled;
  final TimelineTool activeTool;
  final LeftWorkspaceTab leftTab;
  final InspectorTab inspectorTab;
  final String? selectedWordId;
  final String searchQuery;
  final String fontFamily;
  final double fontSizePx;
  final double positionY;
  final int activeColorHex;
  final String bilingualTarget; // 'off' | 'en' | 'ru' | 'lv'
  final double videoScale;
  final double audioVolumeDb;
  final int silenceMinPauseMs;
  final int crossfadeMs;
  final bool trackCaptionVisible;
  final bool trackVideoVisible;
  final bool trackAudioMuted;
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

  String get activeModelShort {
    switch (language) {
      case 'en':
        return 'EN · Parakeet';
      case 'ru':
        return 'RU · GigaAM';
      default:
        return 'LV · AiLab';
    }
  }

  String get bilingualSubtitle {
    if (bilingualTarget == 'ru') {
      return language == 'ru'
          ? 'Каждая вырезанная фраза сразу сокращает видео.'
          : 'Каждая фраза обновляет таймлайн локально.';
    }
    if (bilingualTarget == 'lv') {
      return 'Sveiki, šodien montējam ātri un lokāli!';
    }
    return language == 'lv'
        ? 'Hello, today we edit fast and free!'
        : 'Every deleted phrase ripples on-device.';
  }

  List<TranscriptWord> get activeWords => words.where((w) => !w.deleted).toList();

  int get fillerCount => words.where((w) => w.isFiller && !w.deleted).length;

  TranscriptWord? get wordAtPlayhead {
    final active = activeWords;
    if (active.isEmpty) return null;
    for (final w in active) {
      if (playheadMs >= w.startMs && playheadMs <= w.endMs) return w;
    }
    // Nearest prior active word
    TranscriptWord candidate = active.first;
    for (final w in active) {
      if (w.startMs <= playheadMs) {
        candidate = w;
      } else {
        break;
      }
    }
    return candidate;
  }

  /// Active 3-word caption chunk around the playhead for crisp viral pacing.
  List<TranscriptWord> get captionChunkAtPlayhead {
    final active = activeWords;
    if (active.isEmpty) return const [];
    final current = wordAtPlayhead ?? active.first;
    final idx = active.indexWhere((w) => w.id == current.id);
    if (idx < 0) return active.take(3).toList();
    final chunkStart = (idx ~/ 3) * 3;
    final chunkEnd = (chunkStart + 3).clamp(0, active.length);
    return active.sublist(chunkStart, chunkEnd);
  }

  EditorState copyWith({
    String? projectName,
    String? language,
    List<TranscriptWord>? words,
    String? templateId,
    int? playheadMs,
    bool? isPlaying,
    bool? loopEnabled,
    CanvasAspectRatio? aspectRatio,
    bool? safeZonesVisible,
    double? timelineZoom,
    bool? snapEnabled,
    TimelineTool? activeTool,
    LeftWorkspaceTab? leftTab,
    InspectorTab? inspectorTab,
    String? selectedWordId,
    bool clearSelectedWord = false,
    String? searchQuery,
    String? fontFamily,
    double? fontSizePx,
    double? positionY,
    int? activeColorHex,
    String? bilingualTarget,
    double? videoScale,
    double? audioVolumeDb,
    int? silenceMinPauseMs,
    int? crossfadeMs,
    bool? trackCaptionVisible,
    bool? trackVideoVisible,
    bool? trackAudioMuted,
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
      projectName: projectName ?? this.projectName,
      language: language ?? this.language,
      words: words ?? this.words,
      templateId: templateId ?? this.templateId,
      playheadMs: playheadMs ?? this.playheadMs,
      isPlaying: isPlaying ?? this.isPlaying,
      loopEnabled: loopEnabled ?? this.loopEnabled,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      safeZonesVisible: safeZonesVisible ?? this.safeZonesVisible,
      timelineZoom: timelineZoom ?? this.timelineZoom,
      snapEnabled: snapEnabled ?? this.snapEnabled,
      activeTool: activeTool ?? this.activeTool,
      leftTab: leftTab ?? this.leftTab,
      inspectorTab: inspectorTab ?? this.inspectorTab,
      selectedWordId:
          clearSelectedWord ? null : (selectedWordId ?? this.selectedWordId),
      searchQuery: searchQuery ?? this.searchQuery,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSizePx: fontSizePx ?? this.fontSizePx,
      positionY: positionY ?? this.positionY,
      activeColorHex: activeColorHex ?? this.activeColorHex,
      bilingualTarget: bilingualTarget ?? this.bilingualTarget,
      videoScale: videoScale ?? this.videoScale,
      audioVolumeDb: audioVolumeDb ?? this.audioVolumeDb,
      silenceMinPauseMs: silenceMinPauseMs ?? this.silenceMinPauseMs,
      crossfadeMs: crossfadeMs ?? this.crossfadeMs,
      trackCaptionVisible: trackCaptionVisible ?? this.trackCaptionVisible,
      trackVideoVisible: trackVideoVisible ?? this.trackVideoVisible,
      trackAudioMuted: trackAudioMuted ?? this.trackAudioMuted,
      magic: magic ?? this.magic,
      teleprompterOpen: teleprompterOpen ?? this.teleprompterOpen,
      teleprompterPlaying: teleprompterPlaying ?? this.teleprompterPlaying,
      teleprompterMirrored: teleprompterMirrored ?? this.teleprompterMirrored,
      teleprompterWpm: teleprompterWpm ?? this.teleprompterWpm,
      uppercaseOverride: clearUppercaseOverride
          ? null
          : (uppercaseOverride ?? this.uppercaseOverride),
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
            projectName: 'Rīga Launch Reel',
            language: 'lv',
            words: _seedWords('lv'),
            templateId: 'hormozi-pop',
            playheadMs: 650,
            isPlaying: false,
            loopEnabled: true,
            aspectRatio: CanvasAspectRatio.r9x16,
            safeZonesVisible: false,
            timelineZoom: 1.0,
            snapEnabled: true,
            activeTool: TimelineTool.select,
            leftTab: LeftWorkspaceTab.transcript,
            inspectorTab: InspectorTab.caption,
            selectedWordId: 'w2',
            searchQuery: '',
            fontFamily: 'Montserrat',
            fontSizePx: 62,
            positionY: 0.72,
            activeColorHex: 0xFFFFE042,
            bilingualTarget: 'off',
            videoScale: 1.0,
            audioVolumeDb: 0.0,
            silenceMinPauseMs: 450,
            crossfadeMs: 20,
            trackCaptionVisible: true,
            trackVideoVisible: true,
            trackAudioMuted: false,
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
  Timer? _playbackTimer;

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  void _pushHistory(List<TranscriptWord> nextWords) {
    _undoStack.add(List<TranscriptWord>.from(state.words));
    _redoStack.clear();
    state = state.copyWith(
      words: nextWords,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void togglePlayback() {
    if (state.isPlaying) {
      _playbackTimer?.cancel();
      _playbackTimer = null;
      state = state.copyWith(isPlaying: false);
      return;
    }

    var startMs = state.playheadMs;
    if (startMs >= state.totalDurationMs) {
      startMs = 0;
    }
    state = state.copyWith(isPlaying: true, playheadMs: startMs);
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final next = state.playheadMs + 33;
      if (next >= state.totalDurationMs) {
        if (state.loopEnabled) {
          state = state.copyWith(playheadMs: 0);
        } else {
          _playbackTimer?.cancel();
          _playbackTimer = null;
          state = state.copyWith(isPlaying: false, playheadMs: state.totalDurationMs);
        }
      } else {
        state = state.copyWith(playheadMs: next);
      }
    });
  }

  void skipToStart() {
    state = state.copyWith(playheadMs: 0);
  }

  void stepFrame(int deltaFrames) {
    final next = (state.playheadMs + deltaFrames * 33).clamp(0, state.totalDurationMs);
    state = state.copyWith(playheadMs: next);
  }

  void toggleLoop() {
    state = state.copyWith(loopEnabled: !state.loopEnabled);
  }

  void setAspectRatio(CanvasAspectRatio ratio) {
    state = state.copyWith(aspectRatio: ratio);
  }

  void toggleSafeZones() {
    state = state.copyWith(safeZonesVisible: !state.safeZonesVisible);
  }

  void setLeftTab(LeftWorkspaceTab tab) {
    state = state.copyWith(leftTab: tab);
  }

  void setInspectorTab(InspectorTab tab) {
    state = state.copyWith(inspectorTab: tab);
  }

  void setActiveTool(TimelineTool tool) {
    state = state.copyWith(activeTool: tool);
  }

  void toggleSnap() {
    state = state.copyWith(snapEnabled: !state.snapEnabled);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void selectAndSeekWord(TranscriptWord word) {
    state = state.copyWith(
      selectedWordId: word.id,
      playheadMs: word.startMs + ((word.endMs - word.startMs) ~/ 3),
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
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _undoStack.clear();
    _redoStack.clear();
    state = state.copyWith(
      language: lang,
      words: _seedWords(lang),
      playheadMs: 650,
      isPlaying: false,
      selectedWordId: 'w2',
      canUndo: false,
      canRedo: false,
    );
  }

  void setTemplate(String id) {
    final spec = kViralTemplates.firstWhere(
      (t) => t.id == id,
      orElse: () => kViralTemplates.first,
    );
    state = state.copyWith(
      templateId: id,
      fontFamily: spec.defaultFont,
      activeColorHex: spec.pillBgHex ?? spec.activeHex,
      positionY: spec.behindSubject ? 0.42 : 0.72,
      bilingualTarget: id == 'bilingual-dual'
          ? (state.bilingualTarget == 'off' ? 'en' : state.bilingualTarget)
          : state.bilingualTarget,
      clearUppercaseOverride: true,
    );
  }

  void setFontFamily(String family) {
    state = state.copyWith(fontFamily: family);
  }

  void setFontSizePx(double size) {
    state = state.copyWith(fontSizePx: size.clamp(36, 96));
  }

  void setPositionY(double y) {
    state = state.copyWith(positionY: y.clamp(0.15, 0.88));
  }

  void setActiveColorHex(int hex) {
    state = state.copyWith(activeColorHex: hex);
  }

  void setBilingualTarget(String target) {
    state = state.copyWith(bilingualTarget: target);
  }

  void setVideoScale(double scale) {
    state = state.copyWith(videoScale: scale.clamp(0.8, 1.5));
  }

  void setAudioVolumeDb(double db) {
    state = state.copyWith(audioVolumeDb: db.clamp(-24, 6));
  }

  void setSilenceMinPauseMs(int ms) {
    state = state.copyWith(silenceMinPauseMs: ms.clamp(200, 1200));
  }

  void setCrossfadeMs(int ms) {
    state = state.copyWith(crossfadeMs: ms.clamp(0, 120));
  }

  void toggleTrackCaptionVisible() {
    state = state.copyWith(trackCaptionVisible: !state.trackCaptionVisible);
  }

  void toggleTrackVideoVisible() {
    state = state.copyWith(trackVideoVisible: !state.trackVideoVisible);
  }

  void toggleTrackAudioMuted() {
    state = state.copyWith(trackAudioMuted: !state.trackAudioMuted);
  }

  void toggleUppercaseOverride() {
    state = state.copyWith(uppercaseOverride: !state.effectiveUppercase);
  }

  void scrubTo(int ms) {
    var clamped = ms.clamp(0, state.totalDurationMs);
    if (state.snapEnabled && !state.isPlaying) {
      for (final w in state.words) {
        if ((w.startMs - clamped).abs() <= 45) {
          clamped = w.startMs;
          break;
        }
      }
    }
    state = state.copyWith(playheadMs: clamped);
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

  String _formatAss(int ms) {
    final h = (ms ~/ 3600000).toString();
    final m = ((ms % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final s = ((ms % 60000) ~/ 1000).toString().padLeft(2, '0');
    final cs = ((ms % 1000) ~/ 10).toString().padLeft(2, '0');
    return '$h:$m:$s.$cs';
  }

  String buildProjectJson() {
    return jsonEncode({
      'schema_version': '1.0.0',
      'id': 'riga-launch-reel',
      'name': state.projectName,
      'canvas': {
        'width': state.aspectRatio.width,
        'height': state.aspectRatio.height,
        'fps': 30.0,
      },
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
        'min_pause_ms': state.silenceMinPauseMs,
        'pause_padding_ms': 80,
        'crossfade_ms': state.crossfadeMs,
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
    final buf = StringBuffer();
    var cueIdx = 1;
    for (var i = 0; i < active.length; i += 4) {
      final chunk = active.sublist(i, (i + 4).clamp(0, active.length));
      buf.writeln('$cueIdx');
      buf.writeln('${_formatSrt(chunk.first.startMs)} --> ${_formatSrt(chunk.last.endMs)}');
      buf.writeln(chunk.map((w) => w.text).join(' '));
      buf.writeln();
      cueIdx++;
    }
    return buf.toString();
  }

  String exportAss() {
    final active = state.activeWords;
    final header = '''[Script Info]
Title: ${state.projectName}
ScriptType: v4.00+
PlayResX: ${state.aspectRatio.width}
PlayResY: ${state.aspectRatio.height}

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,${state.fontFamily},${state.fontSizePx.round()},&H00F6F4F4,&H00045DE8,&H000B0B0D,&H80000000,-1,0,0,0,100,100,0,0,1,3,0,2,48,48,180,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text''';
    if (active.isEmpty) return header;
    final buf = StringBuffer(header)..writeln();
    for (var i = 0; i < active.length; i += 3) {
      final chunk = active.sublist(i, (i + 3).clamp(0, active.length));
      final kText = chunk.map((w) {
        final durCs = ((w.endMs - w.startMs) ~/ 10).clamp(10, 500);
        final txt = state.effectiveUppercase ? w.text.toUpperCase() : w.text;
        return '{\\kf$durCs}$txt';
      }).join(' ');
      buf.writeln(
        'Dialogue: 0,${_formatAss(chunk.first.startMs)},${_formatAss(chunk.last.endMs)},Default,,0,0,0,,$kText',
      );
    }
    return buf.toString();
  }
}
