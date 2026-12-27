import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';

class TeleprompterOverlay extends ConsumerWidget {
  const TeleprompterOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    if (!state.teleprompterOpen) return const SizedBox.shrink();

    final scriptText = state.activeWords.map((w) => w.text).join(' ');

    return Positioned(
      top: 12,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xE612100E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x66E85D04)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.videocam_outlined, size: 16, color: Color(0xFFE85D04)),
                const SizedBox(width: 6),
                const Text(
                  'Teleprompter',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  tooltip: state.teleprompterPlaying ? 'Pause' : 'Scroll',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ctrl.setTeleprompterPlaying(!state.teleprompterPlaying),
                  icon: Icon(
                    state.teleprompterPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                ),
                IconButton(
                  tooltip: 'Mirror',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ctrl.setTeleprompterMirrored(!state.teleprompterMirrored),
                  icon: Icon(
                    Icons.flip_rounded,
                    size: 18,
                    color: state.teleprompterMirrored ? const Color(0xFFE85D04) : null,
                  ),
                ),
                IconButton(
                  tooltip: 'Close teleprompter',
                  visualDensity: VisualDensity.compact,
                  onPressed: ctrl.toggleTeleprompter,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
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
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFF3EFEA),
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  '${state.teleprompterWpm.round()} WPM',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFB0A69B)),
                ),
                Expanded(
                  child: Slider(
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
