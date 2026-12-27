import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';
import 'teleprompter_overlay.dart';

/// Center #0B0B0D canvas well with exact aspect-ratio preview stage, safe zones,
/// kinetic captions, and 42px transport bar.
class MonitorPane extends ConsumerWidget {
  const MonitorPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);

    return Container(
      color: StudioColors.well,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Center(
                child: AspectRatio(
                  aspectRatio: state.aspectRatio.value,
                  child: _PreviewStage(state: state),
                ),
              ),
            ),
          ),
          // 42px Transport Bar (adaptive for narrow phone widths)
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: const BoxDecoration(
              color: StudioColors.panel,
              border: Border(top: BorderSide(color: StudioColors.border)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 460;
                return Row(
                  children: [
                    // Timecode readout
                    Text(
                      formatTimecode(state.playheadMs),
                      style: studioMonoStyle(
                        fontSize: narrow ? 10 : 11,
                        color: StudioColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!narrow)
                      Text(
                        ' / ${formatTimecode(state.totalDurationMs)}',
                        style: studioMonoStyle(
                          fontSize: 11,
                          color: StudioColors.textMuted,
                        ),
                      ),
                    const Spacer(),
                    StudioIconButton(
                      icon: Icons.skip_previous_rounded,
                      tooltip: 'Jump to start',
                      onPressed: ctrl.skipToStart,
                      boxSize: 26,
                      size: 16,
                    ),
                    if (!narrow)
                      StudioIconButton(
                        icon: Icons.chevron_left_rounded,
                        tooltip: 'Previous frame',
                        onPressed: () => ctrl.stepFrame(-1),
                        boxSize: 26,
                        size: 16,
                      ),
                    const SizedBox(width: 2),
                    Material(
                      color: StudioColors.textPrimary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: ctrl.togglePlayback,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: Icon(
                            state.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 18,
                            color: StudioColors.well,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    if (!narrow)
                      StudioIconButton(
                        icon: Icons.chevron_right_rounded,
                        tooltip: 'Next frame',
                        onPressed: () => ctrl.stepFrame(1),
                        boxSize: 26,
                        size: 16,
                      ),
                    StudioIconButton(
                      icon: Icons.repeat_rounded,
                      tooltip: 'Loop playback',
                      active: state.loopEnabled,
                      onPressed: ctrl.toggleLoop,
                      boxSize: 26,
                      size: 15,
                    ),
                    const Spacer(),
                    // Aspect ratio switcher
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: StudioColors.control,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: StudioColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<CanvasAspectRatio>(
                          value: state.aspectRatio,
                          isDense: true,
                          dropdownColor: StudioColors.controlHover,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 13,
                            color: StudioColors.textMuted,
                          ),
                          style: studioMonoStyle(
                            fontSize: 10,
                            color: StudioColors.textPrimary,
                          ),
                          items: CanvasAspectRatio.values
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(r.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) ctrl.setAspectRatio(v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    StudioIconButton(
                      icon: Icons.grid_3x3_rounded,
                      tooltip: 'Toggle safe zones',
                      active: state.safeZonesVisible,
                      onPressed: ctrl.toggleSafeZones,
                      boxSize: 26,
                      size: 15,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewStage extends StatelessWidget {
  const _PreviewStage({required this.state});

  final EditorState state;

  @override
  Widget build(BuildContext context) {
    final tpl = state.activeTemplate;
    final chunk = state.captionChunkAtPlayhead;
    final activeId = state.wordAtPlayhead?.id;
    final scaleFactor = state.magic.autoZoom && state.playheadMs > 1800
        ? state.videoScale * 1.07
        : state.videoScale;

    final captionLayer = state.trackCaptionVisible
        ? Align(
            alignment: Alignment(0, (state.positionY - 0.5) * 2.0),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (chunk.isEmpty)
                    const Text(
                      '—',
                      style: TextStyle(fontSize: 20, color: StudioColors.textMuted),
                    )
                  else
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: chunk.map((w) {
                        final txt = state.effectiveUppercase
                            ? w.text.toUpperCase()
                            : w.text;
                        final isActive = w.id == activeId;
                        final isPill = isActive && tpl.pillBgHex != null;
                        final activeColor = Color(state.activeColorHex);

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          padding: isPill
                              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
                              : EdgeInsets.zero,
                          decoration: BoxDecoration(
                            color: isPill ? activeColor : null,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            txt,
                            style: TextStyle(
                              fontSize: (state.fontSizePx * 0.34) * tpl.fontScale,
                              fontWeight: tpl.id == 'minimal-editorial'
                                  ? FontWeight.w500
                                  : FontWeight.w900,
                              letterSpacing:
                                  tpl.id == 'behind-subject' ? -0.6 : -0.2,
                              color: isPill
                                  ? Colors.white
                                  : (isActive
                                      ? activeColor
                                      : Color(tpl.baseHex)),
                              shadows: const [
                                Shadow(
                                  blurRadius: 10,
                                  offset: Offset(0, 2),
                                  color: Colors.black87,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  if (state.bilingualTarget != 'off' ||
                      tpl.id == 'bilingual-dual') ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        state.bilingualSubtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: StudioColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        : const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF15161B),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: StudioColors.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Studio backdrop simulating real lit talking-head frame
          if (state.trackVideoVisible)
            Transform.scale(
              scale: scaleFactor,
              child: CustomPaint(
                painter: _StudioStagePainter(
                  cutoutActive: state.magic.subjectCutout || tpl.behindSubject,
                ),
              ),
            ),
          // Behind-subject mode places captions behind speaker foreground silhouette
          if (tpl.behindSubject) ...[
            captionLayer,
            if (state.trackVideoVisible)
              Transform.scale(
                scale: scaleFactor,
                child: const CustomPaint(painter: _SpeakerSilhouettePainter()),
              ),
          ] else ...[
            if (state.trackVideoVisible)
              Transform.scale(
                scale: scaleFactor,
                child: const CustomPaint(painter: _SpeakerSilhouettePainter()),
              ),
            captionLayer,
          ],
          // Safe zone overlay guides (Reels/TikTok/Shorts framing)
          if (state.safeZonesVisible)
            const IgnorePointer(
              child: CustomPaint(painter: _SafeZonesPainter()),
            ),
          // Subtle corner source readout
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                state.activeModelLabel,
                style: studioMonoStyle(fontSize: 9, color: StudioColors.textSecondary),
              ),
            ),
          ),
          const TeleprompterOverlay(),
        ],
      ),
    );
  }
}

class _StudioStagePainter extends CustomPainter {
  const _StudioStagePainter({required this.cutoutActive});

  final bool cutoutActive;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Neutral studio backdrop with subtle key light falloff
    final bg = LinearGradient(
      colors: cutoutActive
          ? const [Color(0xFF23262F), Color(0xFF14161B), Color(0xFF0E0F13)]
          : const [Color(0xFF262321), Color(0xFF171618), Color(0xFF101013)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
    canvas.drawRect(rect, Paint()..shader = bg.createShader(rect));

    // Soft studio key-light vignette
    final radial = RadialGradient(
      center: const Alignment(0, -0.2),
      radius: 0.85,
      colors: [
        Colors.white.withValues(alpha: cutoutActive ? 0.08 : 0.05),
        Colors.transparent,
      ],
    );
    canvas.drawRect(rect, Paint()..shader = radial.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _StudioStagePainter oldDelegate) =>
      oldDelegate.cutoutActive != cutoutActive;
}

class _SpeakerSilhouettePainter extends CustomPainter {
  const _SpeakerSilhouettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF333642).withValues(alpha: 0.88),
          const Color(0xFF1D1F27).withValues(alpha: 0.96),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);

    // Subtle geometric speaker silhouette for framing & behind-subject preview
    final headCenter = Offset(cx, size.height * 0.37);
    final headRadius = size.shortestSide * 0.145;
    canvas.drawCircle(headCenter, headRadius, bodyPaint);

    final shoulders = Path()
      ..moveTo(cx - size.width * 0.38, size.height)
      ..quadraticBezierTo(
        cx - size.width * 0.36,
        size.height * 0.54,
        cx - headRadius * 0.72,
        size.height * 0.52,
      )
      ..lineTo(cx + headRadius * 0.72, size.height * 0.52)
      ..quadraticBezierTo(
        cx + size.width * 0.36,
        size.height * 0.54,
        cx + size.width * 0.38,
        size.height,
      )
      ..close();
    canvas.drawPath(shoulders, bodyPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SafeZonesPainter extends CustomPainter {
  const _SafeZonesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    // 10% action safe & 20% bottom Reels UI safe guide
    final safeRect = Rect.fromLTRB(
      size.width * 0.08,
      size.height * 0.10,
      size.width * 0.92,
      size.height * 0.80,
    );
    canvas.drawRect(safeRect, paint);

    // Center vertical crosshair tick
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    canvas.drawLine(Offset(cx - 8, cy), Offset(cx + 8, cy), paint);
    canvas.drawLine(Offset(cx, cy - 8), Offset(cx, cy + 8), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
