import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';

/// Full-width magnetic Pro NLE Timeline with 34px toolbar, 112px track headers,
/// interactive CustomPainter time ruler, 3 synced lanes (T1, V1, A1 waveform),
/// and full-height #E85D04 playhead needle.
class TimelinePanel extends ConsumerWidget {
  const TimelinePanel({super.key, this.height = 220});

  final double height;

  static const double _headerWidth = 112;
  static const double _rulerHeight = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);
    final totalMs = state.totalDurationMs.clamp(1, 600000);

    return Container(
      height: height,
      color: StudioColors.panel,
      child: Column(
        children: [
          // 34px Timeline toolbar
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: const BoxDecoration(
              color: StudioColors.rail,
              border: Border(
                top: BorderSide(color: StudioColors.border),
                bottom: BorderSide(color: StudioColors.border),
              ),
            ),
            child: Row(
              children: [
                StudioIconButton(
                  icon: Icons.near_me_outlined,
                  tooltip: 'Select tool',
                  active: state.activeTool == TimelineTool.select,
                  onPressed: () => ctrl.setActiveTool(TimelineTool.select),
                  boxSize: 24,
                  size: 14,
                ),
                const SizedBox(width: 2),
                StudioIconButton(
                  icon: Icons.content_cut_rounded,
                  tooltip: 'Razor tool',
                  active: state.activeTool == TimelineTool.razor,
                  onPressed: () => ctrl.setActiveTool(TimelineTool.razor),
                  boxSize: 24,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Container(width: 1, height: 14, color: StudioColors.borderStrong),
                const SizedBox(width: 6),
                if (state.fillerCount > 0)
                  InkWell(
                    onTap: ctrl.removeAllFillers,
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: StudioColors.control,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: StudioColors.border),
                      ),
                      child: Text(
                        'Cut ${state.fillerCount} filler${state.fillerCount == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: StudioColors.fillerAmber,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                StudioIconButton(
                  icon: Icons.align_horizontal_center_rounded,
                  tooltip: 'Snap to word boundaries',
                  active: state.snapEnabled,
                  onPressed: ctrl.toggleSnap,
                  boxSize: 24,
                  size: 14,
                ),
                const SizedBox(width: 6),
                StudioIconButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom out',
                  onPressed: () => ctrl.setTimelineZoom(state.timelineZoom - 0.5),
                  boxSize: 22,
                  size: 14,
                ),
                SizedBox(
                  width: 82,
                  child: StudioSlider(
                    value: state.timelineZoom,
                    min: 1.0,
                    max: 4.0,
                    onChanged: ctrl.setTimelineZoom,
                  ),
                ),
                StudioIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom in',
                  onPressed: () => ctrl.setTimelineZoom(state.timelineZoom + 0.5),
                  boxSize: 22,
                  size: 14,
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => ctrl.setTimelineZoom(1.0),
                  borderRadius: BorderRadius.circular(3),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    child: Text(
                      'Fit',
                      style: studioMonoStyle(
                        fontSize: 10,
                        color: StudioColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Track Headers + Scrollable Ruler & Lanes
          Expanded(
            child: Row(
              children: [
                // Fixed 112px track headers
                Container(
                  width: _headerWidth,
                  decoration: const BoxDecoration(
                    color: StudioColors.rail,
                    border: Border(right: BorderSide(color: StudioColors.border)),
                  ),
                  child: Column(
                    children: [
                      // Empty corner matching ruler height
                      Container(
                        height: _rulerHeight,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.centerLeft,
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: StudioColors.border)),
                        ),
                        child: Text(
                          '${state.activeWords.length} cuts',
                          style: studioMonoStyle(
                            fontSize: 9,
                            color: StudioColors.textMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _TrackHeaderRow(
                          code: 'T1',
                          label: 'Captions',
                          icon: state.trackCaptionVisible
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          active: state.trackCaptionVisible,
                          onToggle: ctrl.toggleTrackCaptionVisible,
                        ),
                      ),
                      Expanded(
                        child: _TrackHeaderRow(
                          code: 'V1',
                          label: 'Video',
                          icon: state.trackVideoVisible
                              ? Icons.videocam_outlined
                              : Icons.videocam_off_outlined,
                          active: state.trackVideoVisible,
                          onToggle: ctrl.toggleTrackVideoVisible,
                        ),
                      ),
                      Expanded(
                        child: _TrackHeaderRow(
                          code: 'A1',
                          label: 'Voice',
                          icon: state.trackAudioMuted
                              ? Icons.volume_off_outlined
                              : Icons.volume_up_outlined,
                          active: !state.trackAudioMuted,
                          onToggle: ctrl.toggleTrackAudioMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                // Interactive timeline tracks canvas
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final canvasWidth =
                          math.max(constraints.maxWidth, 240.0) * state.timelineZoom;
                      void seekFromLocalX(double dx) {
                        final ratio = (dx / canvasWidth).clamp(0.0, 1.0);
                        ctrl.scrubTo((ratio * totalMs).round());
                      }

                      final playheadX =
                          (state.playheadMs / totalMs).clamp(0.0, 1.0) * canvasWidth;

                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) => seekFromLocalX(d.localPosition.dx),
                          onHorizontalDragUpdate: (d) =>
                              seekFromLocalX(d.localPosition.dx),
                          child: SizedBox(
                            width: canvasWidth,
                            child: Stack(
                              children: [
                                Column(
                                  children: [
                                    // Ruler
                                    Container(
                                      height: _rulerHeight,
                                      decoration: const BoxDecoration(
                                        color: StudioColors.rail,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: StudioColors.border,
                                          ),
                                        ),
                                      ),
                                      child: CustomPaint(
                                        size: Size(canvasWidth, _rulerHeight),
                                        painter: _RulerPainter(
                                          totalMs: totalMs,
                                        ),
                                      ),
                                    ),
                                    // T1 Captions Lane
                                    Expanded(
                                      child: _TrackLaneShell(
                                        child: _CaptionLanePainterWidget(
                                          words: state.words,
                                          totalMs: totalMs,
                                          playheadMs: state.playheadMs,
                                          visible: state.trackCaptionVisible,
                                          onWordTap: (w) {
                                            if (state.activeTool ==
                                                TimelineTool.razor) {
                                              ctrl.toggleWordDeleted(w.id);
                                            } else {
                                              ctrl.selectAndSeekWord(w);
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                    // V1 Video Filmstrip Lane
                                    Expanded(
                                      child: _TrackLaneShell(
                                        child: CustomPaint(
                                          size: Size(canvasWidth, 46),
                                          painter: _VideoLanePainter(
                                            words: state.words,
                                            totalMs: totalMs,
                                            visible: state.trackVideoVisible,
                                            autoZoom: state.magic.autoZoom,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // A1 Audio Waveform Lane
                                    Expanded(
                                      child: _TrackLaneShell(
                                        isLast: true,
                                        child: CustomPaint(
                                          size: Size(canvasWidth, 46),
                                          painter: _WaveformLanePainter(
                                            words: state.words,
                                            totalMs: totalMs,
                                            muted: state.trackAudioMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // Full-height #E85D04 playhead needle
                                Positioned(
                                  left: (playheadX - 6).clamp(0.0, canvasWidth - 12),
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: SizedBox(
                                      width: 12,
                                      child: CustomPaint(
                                        painter: _PlayheadPainter(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackHeaderRow extends StatelessWidget {
  const _TrackHeaderRow({
    required this.code,
    required this.label,
    required this.icon,
    required this.active,
    required this.onToggle,
  });

  final String code;
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: StudioColors.border)),
      ),
      child: Row(
        children: [
          Text(
            code,
            style: studioMonoStyle(
              fontSize: 10,
              color: StudioColors.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: active
                    ? StudioColors.textPrimary
                    : StudioColors.textMuted,
              ),
            ),
          ),
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(3),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                icon,
                size: 13,
                color: active ? StudioColors.textSecondary : StudioColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackLaneShell extends StatelessWidget {
  const _TrackLaneShell({required this.child, this.isLast = false});

  final Widget child;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: StudioColors.well,
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: StudioColors.border)),
      ),
      child: child,
    );
  }
}

class _CaptionLanePainterWidget extends StatelessWidget {
  const _CaptionLanePainterWidget({
    required this.words,
    required this.totalMs,
    required this.playheadMs,
    required this.visible,
    required this.onWordTap,
  });

  final List<TranscriptWord> words;
  final int totalMs;
  final int playheadMs;
  final bool visible;
  final ValueChanged<TranscriptWord> onWordTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Opacity(
          opacity: visible ? 1.0 : 0.35,
          child: Stack(
            children: words.map((word) {
              final left = (word.startMs / totalMs) * w;
              final clipW = math.max(
                14.0,
                ((word.endMs - word.startMs) / totalMs) * w - 2,
              );
              final isCurrent = playheadMs >= word.startMs &&
                  playheadMs <= word.endMs &&
                  !word.deleted;

              return Positioned(
                left: left,
                width: clipW,
                top: 2,
                bottom: 2,
                child: GestureDetector(
                  onTap: () => onWordTap(word),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: word.deleted
                          ? StudioColors.rail
                          : StudioColors.trackCaption,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: word.deleted
                            ? StudioColors.border
                            : (isCurrent
                                ? StudioColors.accent
                                : (word.isFiller
                                    ? StudioColors.fillerAmber.withValues(alpha: 0.65)
                                    : const Color(0xFF4A3D34))),
                        width: isCurrent ? 1.4 : 1,
                      ),
                    ),
                    child: Text(
                      word.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        decoration:
                            word.deleted ? TextDecoration.lineThrough : null,
                        color: word.deleted
                            ? StudioColors.textMuted
                            : (word.isFiller
                                ? StudioColors.fillerAmber
                                : StudioColors.textPrimary),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({required this.totalMs});

  final int totalMs;

  @override
  void paint(Canvas canvas, Size size) {
    final majorPaint = Paint()
      ..color = StudioColors.borderStrong
      ..strokeWidth = 1;
    final minorPaint = Paint()
      ..color = StudioColors.border
      ..strokeWidth = 1;

    final stepMs = 500;
    for (var ms = 0; ms <= totalMs; ms += stepMs) {
      final x = (ms / totalMs) * size.width;
      final isMajor = ms % 1000 == 0;
      canvas.drawLine(
        Offset(x, isMajor ? size.height * 0.42 : size.height * 0.68),
        Offset(x, size.height),
        isMajor ? majorPaint : minorPaint,
      );
      if (isMajor && x + 28 < size.width) {
        final tp = TextPainter(
          text: TextSpan(
            text: formatRulerSec(ms),
            style: studioMonoStyle(fontSize: 9, color: StudioColors.textMuted),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 3, 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) =>
      oldDelegate.totalMs != totalMs;
}

class _VideoLanePainter extends CustomPainter {
  const _VideoLanePainter({
    required this.words,
    required this.totalMs,
    required this.visible,
    required this.autoZoom,
  });

  final List<TranscriptWord> words;
  final int totalMs;
  final bool visible;
  final bool autoZoom;

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()
      ..color = visible ? StudioColors.trackVideo : StudioColors.rail;
    final borderPaint = Paint()
      ..color = StudioColors.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final cutPaint = Paint()..color = StudioColors.well.withValues(alpha: 0.78);
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: visible ? 0.08 : 0.02)
      ..strokeWidth = 1;

    final fullRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(0, 2, size.width, size.height - 2),
      const Radius.circular(4),
    );
    canvas.drawRRect(fullRect, basePaint);
    canvas.drawRRect(fullRect, borderPaint);

    // Subtle filmstrip frame divisions
    for (double x = 28; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 3), Offset(x, size.height - 3), tickPaint);
    }

    // Visual cut gaps for deleted words & keyframe diamonds for auto-zoom emphasis
    final diamondPaint = Paint()..color = StudioColors.textSecondary;
    for (final w in words) {
      final left = (w.startMs / totalMs) * size.width;
      final right = (w.endMs / totalMs) * size.width;
      if (w.deleted) {
        canvas.drawRect(
          Rect.fromLTRB(left, 2, right, size.height - 2),
          cutPaint,
        );
      } else if (autoZoom && w.emphasis) {
        final cx = left + 4;
        final cy = size.height * 0.5;
        final path = Path()
          ..moveTo(cx, cy - 3.5)
          ..lineTo(cx + 3.5, cy)
          ..lineTo(cx, cy + 3.5)
          ..lineTo(cx - 3.5, cy)
          ..close();
        canvas.drawPath(path, diamondPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VideoLanePainter oldDelegate) =>
      oldDelegate.words != words ||
      oldDelegate.visible != visible ||
      oldDelegate.autoZoom != autoZoom;
}

class _WaveformLanePainter extends CustomPainter {
  const _WaveformLanePainter({
    required this.words,
    required this.totalMs,
    required this.muted,
  });

  final List<TranscriptWord> words;
  final int totalMs;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(0, 2, size.width, size.height - 2),
      const Radius.circular(4),
    );
    canvas.drawRRect(bgRect, Paint()..color = StudioColors.trackAudio);
    canvas.drawRRect(
      bgRect,
      Paint()
        ..color = StudioColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final centerY = size.height * 0.5;
    final barPaint = Paint()
      ..color = muted ? StudioColors.waveformMuted : StudioColors.waveform
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final flatPaint = Paint()
      ..color = StudioColors.textMuted.withValues(alpha: 0.25)
      ..strokeWidth = 1;

    // Speech envelope waveform deterministically derived from active word timing
    for (double x = 4; x < size.width - 4; x += 4) {
      final ms = (x / size.width) * totalMs;
      TranscriptWord? match;
      for (final w in words) {
        if (ms >= w.startMs && ms <= w.endMs) {
          match = w;
          break;
        }
      }
      if (match == null || match.deleted) {
        canvas.drawLine(Offset(x, centerY), Offset(x + 1, centerY), flatPaint);
        continue;
      }
      final seed = math.sin(x * 0.37) * 0.5 + math.sin(x * 0.13) * 0.35;
      final ampBase = match.isFiller ? 0.28 : (match.emphasis ? 0.82 : 0.56);
      final halfH = ((ampBase + seed.abs() * 0.22) * (size.height * 0.38))
          .clamp(3.0, size.height * 0.42);
      canvas.drawLine(Offset(x, centerY - halfH), Offset(x, centerY + halfH), barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformLanePainter oldDelegate) =>
      oldDelegate.words != words || oldDelegate.muted != muted;
}

class _PlayheadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final paint = Paint()
      ..color = StudioColors.accent
      ..strokeWidth = 1.5;

    // Small diamond/flag cap inside ruler
    final cap = Path()
      ..moveTo(cx - 5, 0)
      ..lineTo(cx + 5, 0)
      ..lineTo(cx + 5, 8)
      ..lineTo(cx, 13)
      ..lineTo(cx - 5, 8)
      ..close();
    canvas.drawPath(cap, paint);
    canvas.drawLine(Offset(cx, 12), Offset(cx, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
