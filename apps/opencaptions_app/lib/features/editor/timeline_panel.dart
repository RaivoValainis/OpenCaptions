import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';

class TimelinePanel extends ConsumerWidget {
  const TimelinePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    final totalMs = state.totalDurationMs.clamp(1, 600000);
    final activeCount = state.activeWords.length;

    return Container(
      color: const Color(0xFF161310),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text(
                'Timeline',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 10),
              Text(
                '${(state.playheadMs / 1000).toStringAsFixed(2)}s / ${(totalMs / 1000).toStringAsFixed(2)}s · $activeCount active cuts',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFB0A69B),
                ),
              ),
              const Spacer(),
              const Text('Zoom', style: TextStyle(fontSize: 11, color: Color(0xFFB0A69B))),
              SizedBox(
                width: 96,
                child: Slider(
                  value: state.timelineZoom,
                  min: 1.0,
                  max: 4.0,
                  onChanged: ctrl.setTimelineZoom,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Scrubber
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: state.playheadMs.toDouble().clamp(0, totalMs.toDouble()),
              min: 0,
              max: totalMs.toDouble(),
              onChanged: (v) => ctrl.scrubTo(v.round()),
            ),
          ),
          // Video/Word clip lane + caption lane
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: constraints.maxWidth * state.timelineZoom,
                  child: Column(
                    children: [
                      _WordClipTrack(words: state.words, totalMs: totalMs, playheadMs: state.playheadMs),
                      const SizedBox(height: 4),
                      _CaptionTrack(
                        label: state.activeTemplate.name,
                        behindSubject: state.activeTemplate.behindSubject,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WordClipTrack extends StatelessWidget {
  const _WordClipTrack({
    required this.words,
    required this.totalMs,
    required this.playheadMs,
  });

  final List<TranscriptWord> words;
  final int totalMs;
  final int playheadMs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: words.map((w) {
          final flex = (w.endMs - w.startMs).clamp(80, 5000);
          final isActive = playheadMs >= w.startMs && playheadMs <= w.endMs && !w.deleted;
          return Expanded(
            flex: flex,
            child: Container(
              margin: const EdgeInsets.only(right: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: w.deleted
                    ? const Color(0xFF1F1A16)
                    : (isActive ? const Color(0xFFE85D04) : const Color(0xFF2C2621)),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: w.deleted ? const Color(0x18F3EFEA) : const Color(0x30F3EFEA),
                ),
              ),
              child: Text(
                w.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  decoration: w.deleted ? TextDecoration.lineThrough : null,
                  color: w.deleted
                      ? const Color(0xFF7D746B)
                      : (isActive ? const Color(0xFF160900) : const Color(0xFFF3EFEA)),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _CaptionTrack extends StatelessWidget {
  const _CaptionTrack({required this.label, required this.behindSubject});

  final String label;
  final bool behindSubject;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: const Color(0xFF241D15),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0x40E85D04)),
      ),
      child: Text(
        behindSubject ? 'Captions · $label (behind subject)' : 'Captions · $label (foreground)',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: Color(0xFFFFD166), fontWeight: FontWeight.w600),
      ),
    );
  }
}
