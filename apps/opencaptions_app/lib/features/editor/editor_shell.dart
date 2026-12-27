import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/rust_bridge.dart';
import '../../state/editor_controller.dart';
import 'teleprompter_overlay.dart';
import 'timeline_panel.dart';

class EditorShell extends ConsumerStatefulWidget {
  const EditorShell({super.key});

  @override
  ConsumerState<EditorShell> createState() => _EditorShellState();
}

class _EditorShellState extends ConsumerState<EditorShell> {
  int _mobileTab = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorControllerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w >= 1100) {
          // Desktop 3-pane studio
          return Scaffold(
            appBar: _buildAppBar(context, state, compact: false),
            body: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(width: 296, child: _buildInspectorRail(state)),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 3, child: _buildPreviewPane(state)),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 3, child: _buildTranscriptPane(state)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const TimelinePanel(),
              ],
            ),
          );
        }

        if (w >= 700) {
          // Tablet / iPadOS 2-column split + full timeline
          return Scaffold(
            appBar: _buildAppBar(context, state, compact: false),
            body: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(flex: 5, child: _buildPreviewPane(state)),
                      const VerticalDivider(width: 1),
                      Expanded(
                        flex: 6,
                        child: ListView(
                          children: [
                            _buildTranscriptPane(state),
                            const Divider(height: 1),
                            _buildTemplatesPane(state),
                            const Divider(height: 1),
                            _buildMagicPane(state),
                            const Divider(height: 1),
                            _buildModelsPane(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const TimelinePanel(),
              ],
            ),
          );
        }

        // Phone layout (iPhone / Android)
        final pages = [
          SingleChildScrollView(child: _buildTranscriptPane(state)),
          const SingleChildScrollView(child: TimelinePanel()),
          SingleChildScrollView(child: _buildTemplatesPane(state)),
          SingleChildScrollView(child: _buildMagicPane(state)),
          SingleChildScrollView(child: _buildModelsPane()),
        ];

        return Scaffold(
          appBar: _buildAppBar(context, state, compact: true),
          body: Column(
            children: [
              Expanded(flex: 5, child: _buildPreviewPane(state)),
              const Divider(height: 1),
              Expanded(flex: 5, child: pages[_mobileTab]),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _mobileTab,
            onDestinationSelected: (i) => setState(() => _mobileTab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.subtitles_outlined), label: 'Text'),
              NavigationDestination(icon: Icon(Icons.view_timeline_outlined), label: 'Cut'),
              NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Style'),
              NavigationDestination(icon: Icon(Icons.auto_fix_high_outlined), label: 'Magic'),
              NavigationDestination(icon: Icon(Icons.download_for_offline_outlined), label: 'Models'),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    EditorState state, {
    required bool compact,
  }) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    return AppBar(
      titleSpacing: compact ? 10 : 14,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Flexible(
            child: Text(
              'OpenCaptions',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -0.3),
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF231F1B),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x28F3EFEA)),
              ),
              child: Text(
                state.isNativeFfi ? 'Rust FFI' : 'Preview',
                style: const TextStyle(fontSize: 11, color: Color(0xFFB0A69B)),
              ),
            ),
          ],
        ],
      ),
      actions: [
        DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: state.language,
            isDense: true,
            dropdownColor: const Color(0xFF231F1B),
            items: const [
              DropdownMenuItem(value: 'lv', child: Text('LV', style: TextStyle(fontSize: 12))),
              DropdownMenuItem(value: 'en', child: Text('EN', style: TextStyle(fontSize: 12))),
              DropdownMenuItem(value: 'ru', child: Text('RU', style: TextStyle(fontSize: 12))),
            ],
            onChanged: (v) {
              if (v != null) ctrl.setLanguage(v);
            },
          ),
        ),
        IconButton(
          tooltip: 'Undo',
          visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
          onPressed: state.canUndo ? ctrl.undo : null,
          icon: const Icon(Icons.undo_rounded, size: 19),
        ),
        if (!compact)
          IconButton(
            tooltip: 'Redo',
            onPressed: state.canRedo ? ctrl.redo : null,
            icon: const Icon(Icons.redo_rounded, size: 20),
          ),
        IconButton(
          tooltip: 'Teleprompter',
          visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
          onPressed: ctrl.toggleTeleprompter,
          icon: Icon(
            Icons.videocam_outlined,
            size: 19,
            color: state.teleprompterOpen ? const Color(0xFFE85D04) : null,
          ),
        ),
        IconButton(
          tooltip: 'Export SRT',
          visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
          onPressed: () => _showExportDialog(context, ctrl),
          icon: const Icon(Icons.ios_share_rounded, size: 18),
        ),
        const SizedBox(width: 2),
      ],
    );
  }

  Widget _buildInspectorRail(EditorState state) {
    return ListView(
      children: [
        _buildTemplatesPane(state),
        const Divider(height: 1),
        _buildMagicPane(state),
        const Divider(height: 1),
        _buildModelsPane(),
      ],
    );
  }

  Widget _buildPreviewPane(EditorState state) {
    final tpl = state.activeTemplate;
    final activeWords = state.activeWords.take(3).toList();
    final activeId = state.wordAtPlayhead?.id;

    return Container(
      color: const Color(0xFF0E0C0A),
      padding: const EdgeInsets.all(14),
      child: Center(
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF28221D), Color(0xFF14110E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: const Color(0x28F3EFEA)),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const SizedBox.expand(),
                ),
                // Caption layer positioned cleanly inside stage
                Align(
                  alignment: Alignment(0, tpl.behindSubject ? -0.15 : 0.45),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (activeWords.isEmpty)
                          const Text(
                            '—',
                            style: TextStyle(fontSize: 22, color: Color(0xFFB0A69B)),
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: activeWords.map((w) {
                              final txt = state.effectiveUppercase
                                  ? w.text.toUpperCase()
                                  : w.text;
                              final isActive = w.id == activeId;
                              final bg = (isActive && tpl.pillBgHex != null)
                                  ? Color(tpl.pillBgHex!)
                                  : null;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: bg != null
                                    ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
                                    : EdgeInsets.zero,
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  txt,
                                  style: TextStyle(
                                    fontSize: 21 * tpl.fontScale,
                                    fontWeight: FontWeight.w900,
                                    color: isActive
                                        ? Color(tpl.activeHex)
                                        : Color(tpl.baseHex),
                                    shadows: const [
                                      Shadow(blurRadius: 8, color: Colors.black87),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        if (tpl.id == 'bilingual-dual') ...[
                          const SizedBox(height: 6),
                          Text(
                            state.bilingualSubtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFD6CEC4),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Model tag at bottom
                Positioned(
                  bottom: 10,
                  left: 10,
                  right: 10,
                  child: Text(
                    '${state.activeModelLabel} · on-device',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF9F958A)),
                  ),
                ),
                const TeleprompterOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTranscriptPane(EditorState state) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final fillerCount = state.words.where((w) => w.isFiller && !w.deleted).length;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Transcript',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              if (fillerCount > 0)
                TextButton.icon(
                  onPressed: ctrl.removeAllFillers,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                  label: Text('Cut $fillerCount filler${fillerCount == 1 ? '' : 's'}'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap any word to ripple-cut its video and audio segment.',
            style: TextStyle(fontSize: 13, color: Color(0xFFB0A69B)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: state.words.map((w) {
              return FilterChip(
                key: ValueKey('word-${w.id}'),
                label: Text(
                  w.text,
                  style: TextStyle(
                    fontWeight: w.emphasis ? FontWeight.w700 : FontWeight.w500,
                    decoration: w.deleted ? TextDecoration.lineThrough : null,
                    color: w.deleted
                        ? const Color(0xFF8C8278)
                        : (w.isFiller ? const Color(0xFFFFD166) : const Color(0xFFF3EFEA)),
                  ),
                ),
                selected: !w.deleted,
                showCheckmark: false,
                selectedColor: const Color(0xFF28221D),
                backgroundColor: const Color(0xFF171411),
                side: BorderSide(
                  color: w.isFiller && !w.deleted
                      ? const Color(0x80FFD166)
                      : const Color(0x28F3EFEA),
                ),
                onSelected: (_) => ctrl.toggleWordDeleted(w.id),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatesPane(EditorState state) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Caption Styles',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: ctrl.toggleUppercaseOverride,
                child: Text(state.effectiveUppercase ? 'AA' : 'Aa'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: kViralTemplates.map((t) {
              final selected = state.templateId == t.id;
              return ChoiceChip(
                label: Text(t.name, style: const TextStyle(fontSize: 12)),
                selected: selected,
                selectedColor: const Color(0xFFE85D04),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? const Color(0xFF160900) : const Color(0xFFF3EFEA),
                ),
                onSelected: (_) => ctrl.setTemplate(t.id),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMagicPane(EditorState state) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final m = state.magic;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Captions Magic',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Silence trim (Silero VAD)', style: TextStyle(fontSize: 13)),
            value: m.silenceTrim,
            onChanged: (v) => ctrl.updateMagic(m.copyWith(silenceTrim: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Voice isolation (-14 LUFS)', style: TextStyle(fontSize: 13)),
            value: m.denoise,
            onChanged: (v) => ctrl.updateMagic(m.copyWith(denoise: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-zoom framing', style: TextStyle(fontSize: 13)),
            value: m.autoZoom,
            onChanged: (v) => ctrl.updateMagic(m.copyWith(autoZoom: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Speaker cutout matte', style: TextStyle(fontSize: 13)),
            value: m.subjectCutout,
            onChanged: (v) => ctrl.updateMagic(m.copyWith(subjectCutout: v)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Expanded(
                child: Text('Eye contact', style: TextStyle(fontSize: 13)),
              ),
              DropdownButton<EyeContactMode>(
                value: m.eyeContact,
                dropdownColor: const Color(0xFF231F1B),
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: EyeContactMode.off, child: Text('Off', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: EyeContactMode.shaderWarp, child: Text('Shader (60fps)', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: EyeContactMode.neuralDesktop, child: Text('Neural (Desktop)', style: TextStyle(fontSize: 12))),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.updateMagic(m.copyWith(eyeContact: v));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModelsPane() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'On-Device Models (Ungated HF)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ...kDefaultModelPacks.map(
            (m) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      m.languages.split(' ').first,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE85D04),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        Text(
                          '${m.runtime} · ${m.sizeLabel} · ${m.license}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFFB0A69B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showExportDialog(BuildContext context, EditorController ctrl) {
    final srt = ctrl.exportSrt();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export SRT (UTF-8)'),
        content: SelectableText(
          srt.isEmpty ? '(no active words)' : srt,
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: srt));
              Navigator.of(ctx).pop();
            },
            child: const Text('Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
