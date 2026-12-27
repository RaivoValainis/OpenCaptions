import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';

class TeleprompterOverlay extends ConsumerWidget {
  const TeleprompterOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    if (!state.teleprompterOpen) return const SizedBox.shrink();

    final scriptText = state.activeWords.map((w) => w.text).join(' ');

    return Positioned(
      top: 10,
      left: 10,
      right: 10,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xEC101013),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: StudioColors.accent.withValues(alpha: 0.55)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.videocam_outlined,
                  size: 14,
                  color: StudioColors.accent,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Teleprompter',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: StudioColors.textPrimary,
                  ),
                ),
                const Spacer(),
                StudioIconButton(
                  icon: state.teleprompterPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  tooltip: state.teleprompterPlaying ? 'Pause' : 'Scroll',
                  onPressed: () =>
                      ctrl.setTeleprompterPlaying(!state.teleprompterPlaying),
                  boxSize: 24,
                  size: 15,
                ),
                StudioIconButton(
                  icon: Icons.flip_rounded,
                  tooltip: 'Mirror',
                  active: state.teleprompterMirrored,
                  onPressed: () =>
                      ctrl.setTeleprompterMirrored(!state.teleprompterMirrored),
                  boxSize: 24,
                  size: 14,
                ),
                StudioIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Close teleprompter',
                  onPressed: ctrl.toggleTeleprompter,
                  boxSize: 24,
                  size: 14,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                state.teleprompterMirrored ? -1.0 : 1.0,
                1.0,
                1.0,
              ),
              child: Text(
                scriptText.isEmpty ? 'Add words to start reading…' : scriptText,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: StudioColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${state.teleprompterWpm.round()} WPM',
                  style: studioMonoStyle(
                    fontSize: 10,
                    color: StudioColors.textSecondary,
                  ),
                ),
                Expanded(
                  child: StudioSlider(
                    value: state.teleprompterWpm,
                    min: 80,
                    max: 240,
                    onChanged: ctrl.setTeleprompterWpm,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
