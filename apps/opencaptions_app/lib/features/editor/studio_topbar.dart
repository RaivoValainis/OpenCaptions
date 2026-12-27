import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';

/// 44px precision studio header matching CapCut Desktop / OpenCut / DaVinci ergonomics.
class StudioTopBar extends ConsumerWidget {
  const StudioTopBar({
    super.key,
    required this.compact,
  });

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);

    return Container(
      height: 44,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
      decoration: const BoxDecoration(
        color: StudioColors.panel,
        border: Border(bottom: BorderSide(color: StudioColors.border)),
      ),
      child: Row(
        children: [
          const StudioBrandMark(size: 22),
          const SizedBox(width: 8),
          if (!compact) ...[
            const Text(
              'OpenCaptions',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: StudioColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 1,
              height: 14,
              color: StudioColors.borderStrong,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              compact ? 'OpenCaptions' : state.projectName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13 : 12,
                fontWeight: compact ? FontWeight.w700 : FontWeight.w500,
                color: compact ? StudioColors.textPrimary : StudioColors.textSecondary,
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: StudioColors.control,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: StudioColors.border),
              ),
              child: Text(
                '${state.aspectRatio.resolutionLabel} · 30fps · ${state.isNativeFfi ? 'Rust FFI' : 'Preview'}',
                style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
              ),
            ),
          ],
          const Spacer(),
          // Language / ASR specialist model selector
          Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: StudioColors.control,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: StudioColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: state.language,
                isDense: true,
                dropdownColor: StudioColors.controlHover,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 14,
                  color: StudioColors.textSecondary,
                ),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: StudioColors.textPrimary,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'lv',
                    child: Text(compact ? 'LV' : 'LV · AiLab'),
                  ),
                  DropdownMenuItem(
                    value: 'en',
                    child: Text(compact ? 'EN' : 'EN · Parakeet'),
                  ),
                  DropdownMenuItem(
                    value: 'ru',
                    child: Text(compact ? 'RU' : 'RU · GigaAM'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.setLanguage(v);
                },
              ),
            ),
          ),
          const SizedBox(width: 6),
          StudioIconButton(
            icon: Icons.undo_rounded,
            tooltip: 'Undo',
            onPressed: state.canUndo ? ctrl.undo : null,
            boxSize: 26,
            size: 15,
          ),
          if (!compact)
            StudioIconButton(
              icon: Icons.redo_rounded,
              tooltip: 'Redo',
              onPressed: state.canRedo ? ctrl.redo : null,
              boxSize: 26,
              size: 15,
            ),
          StudioIconButton(
            icon: Icons.videocam_outlined,
            tooltip: 'Teleprompter',
            active: state.teleprompterOpen,
            onPressed: ctrl.toggleTeleprompter,
            boxSize: 26,
            size: 15,
          ),
          const SizedBox(width: 6),
          // High-contrast white Export pill matching pro NLE chrome
          Material(
            color: StudioColors.textPrimary,
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              onTap: () => showExportDialog(context, ctrl),
              borderRadius: BorderRadius.circular(5),
              child: Container(
                height: 26,
                padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.ios_share_rounded,
                      size: 13,
                      color: StudioColors.well,
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 5),
                      const Text(
                        'Export',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: StudioColors.well,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Multi-tab export dialog (SRT, ASS Karaoke, Project JSON) with one-click copy.
void showExportDialog(BuildContext context, EditorController ctrl) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _ExportDialogBody(ctrl: ctrl),
  );
}

class _ExportDialogBody extends StatefulWidget {
  const _ExportDialogBody({required this.ctrl});

  final EditorController ctrl;

  @override
  State<_ExportDialogBody> createState() => _ExportDialogBodyState();
}

class _ExportDialogBodyState extends State<_ExportDialogBody> {
  int _tab = 0;
  bool _copied = false;

  String _currentPayload() {
    switch (_tab) {
      case 1:
        return widget.ctrl.exportAss();
      case 2:
        return widget.ctrl.buildProjectJson();
      default:
        return widget.ctrl.exportSrt();
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = _currentPayload();
    final labels = ['SRT', 'ASS Karaoke', 'Project JSON'];

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 460),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: StudioColors.border)),
              ),
              child: Row(
                children: [
                  const Text(
                    'Export Subtitles & Project',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: StudioColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  StudioIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: const BoxDecoration(
                color: StudioColors.rail,
                border: Border(bottom: BorderSide(color: StudioColors.border)),
              ),
              child: Row(
                children: List.generate(labels.length, (i) {
                  final active = _tab == i;
                  return InkWell(
                    onTap: () => setState(() {
                      _tab = i;
                      _copied = false;
                    }),
                    child: Container(
                      alignment: Alignment.center,
                      margin: const EdgeInsets.only(right: 16),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: active ? StudioColors.accent : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? StudioColors.textPrimary
                              : StudioColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: Container(
                color: StudioColors.well,
                padding: const EdgeInsets.all(14),
                child: SingleChildScrollView(
                  child: SelectableText(
                    payload.isEmpty ? '(no active words)' : payload,
                    style: studioMonoStyle(
                      fontSize: 11,
                      color: StudioColors.textPrimary,
                    ).copyWith(height: 1.55),
                  ),
                ),
              ),
            ),
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: StudioColors.border)),
              ),
              child: Row(
                children: [
                  Text(
                    'UTF-8 · Latvian & Cyrillic safe',
                    style: studioMonoStyle(fontSize: 10, color: StudioColors.textMuted),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Close',
                      style: TextStyle(fontSize: 12, color: StudioColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: StudioColors.textPrimary,
                      foregroundColor: StudioColors.well,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: payload));
                      setState(() => _copied = true);
                    },
                    icon: Icon(
                      _copied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 14,
                    ),
                    label: Text(
                      _copied ? 'Copied' : 'Copy',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
