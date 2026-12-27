import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/rust_bridge.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';

/// Left 54px vertical icon rail + 300px top-aligned tabbed pane (Transcript,
/// Media, Captions, Magic, Models).
class LeftWorkspace extends ConsumerWidget {
  const LeftWorkspace({
    super.key,
    this.paneWidth = 300,
    this.railWidth = 54,
  });

  final double paneWidth;
  final double railWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);

    return Row(
      children: [
        // Vertical NLE tool rail
        Container(
          width: railWidth,
          decoration: const BoxDecoration(
            color: StudioColors.rail,
            border: Border(right: BorderSide(color: StudioColors.border)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 6),
              _RailItem(
                icon: Icons.subtitles_outlined,
                label: 'Script',
                active: state.leftTab == LeftWorkspaceTab.transcript,
                onTap: () => ctrl.setLeftTab(LeftWorkspaceTab.transcript),
              ),
              _RailItem(
                icon: Icons.video_library_outlined,
                label: 'Media',
                active: state.leftTab == LeftWorkspaceTab.media,
                onTap: () => ctrl.setLeftTab(LeftWorkspaceTab.media),
              ),
              _RailItem(
                icon: Icons.style_outlined,
                label: 'Style',
                active: state.leftTab == LeftWorkspaceTab.captions,
                onTap: () => ctrl.setLeftTab(LeftWorkspaceTab.captions),
              ),
              _RailItem(
                icon: Icons.auto_fix_high_outlined,
                label: 'Magic',
                active: state.leftTab == LeftWorkspaceTab.magic,
                onTap: () => ctrl.setLeftTab(LeftWorkspaceTab.magic),
              ),
              _RailItem(
                icon: Icons.memory_outlined,
                label: 'Models',
                active: state.leftTab == LeftWorkspaceTab.models,
                onTap: () => ctrl.setLeftTab(LeftWorkspaceTab.models),
              ),
            ],
          ),
        ),
        // Active workspace drawer (strictly top-aligned, zero vertical dead space)
        Container(
          width: paneWidth,
          decoration: const BoxDecoration(
            color: StudioColors.panel,
            border: Border(right: BorderSide(color: StudioColors.border)),
          ),
          child: _buildBody(state.leftTab),
        ),
      ],
    );
  }

  Widget _buildBody(LeftWorkspaceTab tab) {
    switch (tab) {
      case LeftWorkspaceTab.media:
        return const MediaWorkspacePane();
      case LeftWorkspaceTab.captions:
        return const CaptionsWorkspacePane();
      case LeftWorkspaceTab.magic:
        return const MagicWorkspacePane();
      case LeftWorkspaceTab.models:
        return const ModelsWorkspacePane();
      case LeftWorkspaceTab.transcript:
        return const TranscriptWorkspacePane();
    }
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? StudioColors.control : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: active ? StudioColors.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? StudioColors.textPrimary : StudioColors.textMuted,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? StudioColors.textPrimary : StudioColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Flowing document-style transcript editor (zero chunky FilterChip pills).
class TranscriptWorkspacePane extends ConsumerWidget {
  const TranscriptWorkspacePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    final query = state.searchQuery.trim().toLowerCase();
    final activeWordId = state.wordAtPlayhead?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(
          title: 'Transcript',
          trailing: Text(
            '${state.activeWords.length}/${state.words.length} words',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: SizedBox(
            height: 30,
            child: TextField(
              onChanged: ctrl.setSearchQuery,
              style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Filter words…',
                hintStyle: const TextStyle(fontSize: 12, color: StudioColors.textMuted),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 14,
                  color: StudioColors.textMuted,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 30),
                filled: true,
                fillColor: StudioColors.control,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: const BorderSide(color: StudioColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: const BorderSide(color: StudioColors.borderStrong),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _CompactActionButton(
                icon: Icons.content_cut_rounded,
                label: state.fillerCount > 0
                    ? 'Cut ${state.fillerCount} filler${state.fillerCount == 1 ? '' : 's'}'
                    : 'No fillers',
                highlight: state.fillerCount > 0,
                onTap: state.fillerCount > 0 ? ctrl.removeAllFillers : null,
              ),
              _CompactActionButton(
                icon: Icons.translate_rounded,
                label: state.bilingualTarget == 'off'
                    ? 'Translate'
                    : 'Sub: ${state.bilingualTarget.toUpperCase()}',
                highlight: state.bilingualTarget != 'off',
                onTap: () {
                  final next = state.bilingualTarget == 'off'
                      ? (state.language == 'lv' ? 'en' : 'lv')
                      : 'off';
                  ctrl.setBilingualTarget(next);
                  if (next != 'off') {
                    ctrl.setTemplate('bilingual-dual');
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: StudioColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Speaker 1',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatTimecode(0),
                    style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Clean flowing paragraph of interactive word spans
              Wrap(
                spacing: 4,
                runSpacing: 6,
                children: state.words.map((w) {
                  final matchesQuery =
                      query.isNotEmpty && w.text.toLowerCase().contains(query);
                  final isCurrent = w.id == activeWordId && !w.deleted;
                  final isSelected = w.id == state.selectedWordId;

                  Color textColor = StudioColors.textPrimary;
                  if (w.deleted) {
                    textColor = StudioColors.textMuted.withValues(alpha: 0.55);
                  } else if (w.isFiller) {
                    textColor = StudioColors.fillerAmber;
                  } else if (matchesQuery) {
                    textColor = StudioColors.textPrimary;
                  }

                  return Tooltip(
                    message:
                        '${formatTimecode(w.startMs)} — Click to ${w.deleted ? 'restore' : 'ripple-cut'}',
                    child: InkWell(
                      key: ValueKey('word-${w.id}'),
                      borderRadius: BorderRadius.circular(3),
                      onTap: () {
                        ctrl.selectAndSeekWord(w);
                        ctrl.toggleWordDeleted(w.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                        decoration: BoxDecoration(
                          color: matchesQuery
                              ? StudioColors.fillerAmber.withValues(alpha: 0.22)
                              : (isCurrent
                                  ? StudioColors.accent.withValues(alpha: 0.20)
                                  : (isSelected
                                      ? StudioColors.controlHover
                                      : Colors.transparent)),
                          borderRadius: BorderRadius.circular(3),
                          border: Border(
                            bottom: w.isFiller && !w.deleted
                                ? const BorderSide(
                                    color: StudioColors.fillerAmber,
                                    width: 1.5,
                                  )
                                : (isCurrent
                                    ? const BorderSide(
                                        color: StudioColors.accent,
                                        width: 1.5,
                                      )
                                    : BorderSide.none),
                          ),
                        ),
                        child: Text(
                          w.text,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            fontWeight: w.emphasis && !w.deleted
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: textColor,
                            decoration: w.deleted
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            decorationColor: StudioColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StudioColors.rail,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: StudioColors.border),
                ),
                child: const Text(
                  'Click any word to ripple-cut its video, audio, and caption segment. Amber underline marks filler words.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: StudioColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Media bin with dropzone and filmstrip sample clip card.
class MediaWorkspacePane extends ConsumerWidget {
  const MediaWorkspacePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final duration = formatTimecode(state.totalDurationMs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PaneHeader(title: 'Media'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                decoration: BoxDecoration(
                  color: StudioColors.rail,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: StudioColors.borderStrong),
                ),
                child: Column(
                  children: const [
                    Icon(
                      Icons.upload_file_outlined,
                      size: 20,
                      color: StudioColors.textSecondary,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Import local clip',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: StudioColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'MP4, MOV, MKV · processed on-device',
                      style: TextStyle(fontSize: 10, color: StudioColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const StudioSectionLabel('Project Bins'),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: StudioColors.control,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: StudioColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Subtle filmstrip preview thumbnail
                    SizedBox(
                      height: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF282A33), Color(0xFF17181E)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: CustomPaint(
                              painter: _MiniFilmstripPainter(),
                            ),
                          ),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                duration,
                                style: studioMonoStyle(
                                  fontSize: 9,
                                  color: StudioColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.projectName}.mp4',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: StudioColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${state.aspectRatio.resolutionLabel} · 30fps · ${state.activeModelShort}',
                            style: studioMonoStyle(fontSize: 9, color: StudioColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 2-column visual miniature viral template cards with live styled text.
class CaptionsWorkspacePane extends ConsumerWidget {
  const CaptionsWorkspacePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);

    final sampleWord = state.language == 'ru'
        ? 'ЛОКАЛЬНО'
        : (state.language == 'en' ? 'PLAIN TEXT' : 'MONTĒJAM');
    final sampleWordLower = state.language == 'ru'
        ? 'Локально'
        : (state.language == 'en' ? 'Plain text' : 'Montējam');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(
          title: 'Caption Styles',
          trailing: InkWell(
            onTap: ctrl.toggleUppercaseOverride,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: StudioColors.control,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: StudioColors.border),
              ),
              child: Text(
                state.effectiveUppercase ? 'AA' : 'Aa',
                style: studioMonoStyle(
                  fontSize: 10,
                  color: StudioColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kViralTemplates.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.08,
                ),
                itemBuilder: (context, i) {
                  final t = kViralTemplates[i];
                  final selected = state.templateId == t.id;
                  final display = t.uppercase ? sampleWord : sampleWordLower;

                  return InkWell(
                    key: ValueKey('tpl-${t.id}'),
                    onTap: () => ctrl.setTemplate(t.id),
                    borderRadius: BorderRadius.circular(6),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      decoration: BoxDecoration(
                        color: StudioColors.control,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: selected ? StudioColors.accent : StudioColors.border,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: StudioColors.well,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: _TemplateMiniatureText(
                                template: t,
                                text: display,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? StudioColors.textPrimary
                                  : StudioColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                state.activeTemplate.summary,
                style: const TextStyle(fontSize: 11, color: StudioColors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TemplateMiniatureText extends StatelessWidget {
  const _TemplateMiniatureText({required this.template, required this.text});

  final ViralTemplateSpec template;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (template.pillBgHex != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Color(template.pillBgHex!),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(template.activeHex),
          ),
        ),
      );
    }
    if (template.id == 'bilingual-dual') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(template.activeHex),
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Translated line',
            maxLines: 1,
            style: TextStyle(fontSize: 8, color: StudioColors.textSecondary),
          ),
        ],
      );
    }
    if (template.behindSubject) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
              color: Color(template.activeHex),
            ),
          ),
          Container(
            width: 24,
            height: 36,
            decoration: BoxDecoration(
              color: StudioColors.controlHover.withValues(alpha: 0.72),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
          ),
        ],
      );
    }
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: template.id == 'minimal-editorial' ? 11 : 12,
        fontWeight:
            template.id == 'minimal-editorial' ? FontWeight.w500 : FontWeight.w900,
        color: Color(template.activeHex),
      ),
    );
  }
}

/// Restrained Captions Magic rows (no chunky Material switch wall).
class MagicWorkspacePane extends ConsumerWidget {
  const MagicWorkspacePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    final m = state.magic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PaneHeader(title: 'Captions Magic'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _MagicRow(
                title: 'Silence trim',
                meta: 'Silero VAD · >${state.silenceMinPauseMs}ms',
                value: m.silenceTrim,
                onChanged: (v) => ctrl.updateMagic(m.copyWith(silenceTrim: v)),
              ),
              _MagicRow(
                title: 'Voice isolation',
                meta: 'DeepFilterNet · -14 LUFS',
                value: m.denoise,
                onChanged: (v) => ctrl.updateMagic(m.copyWith(denoise: v)),
              ),
              _MagicRow(
                title: 'Auto-zoom framing',
                meta: 'Face Landmarker · 1.0→1.18×',
                value: m.autoZoom,
                onChanged: (v) => ctrl.updateMagic(m.copyWith(autoZoom: v)),
              ),
              _MagicRow(
                title: 'Speaker cutout matte',
                meta: 'MODNet FP16 · behind-subject',
                value: m.subjectCutout,
                onChanged: (v) => ctrl.updateMagic(m.copyWith(subjectCutout: v)),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 10),
              const StudioSectionLabel('Eye Contact Correction'),
              const SizedBox(height: 6),
              Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: StudioColors.control,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: StudioColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<EyeContactMode>(
                    value: m.eyeContact,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: StudioColors.controlHover,
                    style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
                    items: const [
                      DropdownMenuItem(value: EyeContactMode.off, child: Text('Off')),
                      DropdownMenuItem(
                        value: EyeContactMode.shaderWarp,
                        child: Text('Shader Warp (60fps)'),
                      ),
                      DropdownMenuItem(
                        value: EyeContactMode.neuralDesktop,
                        child: Text('Neural Gaze (Desktop)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) ctrl.updateMagic(m.copyWith(eyeContact: v));
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MagicRow extends StatelessWidget {
  const _MagicRow({
    required this.title,
    required this.meta,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String meta;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: StudioColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  meta,
                  style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
                ),
              ],
            ),
          ),
          StudioToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Clean ungated Hugging Face / GitHub Releases model manager.
class ModelsWorkspacePane extends StatelessWidget {
  const ModelsWorkspacePane({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(
          title: 'AI Models',
          trailing: Text(
            'Ungated HF',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: kDefaultModelPacks.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final m = kDefaultModelPacks[i];
              final isInstalled = m.sizeMb <= 25;
              final langCode = m.languages.split(' ').first;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: StudioColors.control,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: StudioColors.border),
                      ),
                      child: Text(
                        langCode,
                        style: studioMonoStyle(
                          fontSize: 9,
                          color: isInstalled
                              ? StudioColors.waveform
                              : StudioColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: StudioColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${m.runtime} · ${m.sizeLabel} · ${m.license}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: studioMonoStyle(
                              fontSize: 9,
                              color: StudioColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PaneHeader extends StatelessWidget {
  const _PaneHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: StudioColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StudioColors.textPrimary,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _CompactActionButton extends StatelessWidget {
  const _CompactActionButton({
    required this.icon,
    required this.label,
    required this.highlight,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: highlight ? StudioColors.controlHover : StudioColors.control,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: highlight ? StudioColors.borderStrong : StudioColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: highlight ? StudioColors.accent : StudioColors.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: onTap != null
                    ? StudioColors.textPrimary
                    : StudioColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniFilmstripPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final framePaint = Paint()
      ..color = StudioColors.border
      ..strokeWidth = 1;
    final step = size.width / 5;
    for (var i = 1; i < 5; i++) {
      canvas.drawLine(Offset(step * i, 0), Offset(step * i, size.height), framePaint);
    }
    final silPaint = Paint()..color = const Color(0xFF3A3D49);
    for (var i = 0; i < 5; i++) {
      final cx = step * (i + 0.5);
      canvas.drawCircle(Offset(cx, size.height * 0.42), 7, silPaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, size.height * 0.78),
            width: 22,
            height: 22,
          ),
          const Radius.circular(8),
        ),
        silPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
