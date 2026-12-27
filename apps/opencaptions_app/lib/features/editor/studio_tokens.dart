import 'package:material_ui/material_ui.dart';

/// Shared neutral Pro NLE palette and compact design tokens.
/// Follows Impeccable (operate.md / craft-floor.md) and Taste Skill rules:
/// restrained neutral chrome with #E85D04 reserved strictly for active state.
class StudioColors {
  const StudioColors._();

  static const Color well = Color(0xFF0B0B0D);
  static const Color rail = Color(0xFF101013);
  static const Color panel = Color(0xFF141417);
  static const Color control = Color(0xFF1D1D22);
  static const Color controlHover = Color(0xFF25252B);
  static const Color border = Color(0xFF26262B);
  static const Color borderStrong = Color(0xFF34343C);

  static const Color textPrimary = Color(0xFFF4F4F6);
  static const Color textSecondary = Color(0xFF9E9EA8);
  static const Color textMuted = Color(0xFF6E6E78);

  /// Active selection ring, playhead needle, and active caption word mark ONLY.
  static const Color accent = Color(0xFFE85D04);
  static const Color fillerAmber = Color(0xFFD9A441);
  static const Color trackVideo = Color(0xFF23252D);
  static const Color trackCaption = Color(0xFF2A2420);
  static const Color trackAudio = Color(0xFF1E2925);
  static const Color waveform = Color(0xFF4CA88B);
  static const Color waveformMuted = Color(0xFF3B3B42);
}

/// Shared monospace tabular text style for timecodes and numeric readouts.
TextStyle studioMonoStyle({
  double fontSize = 11,
  Color color = StudioColors.textMuted,
  FontWeight fontWeight = FontWeight.w500,
}) {
  return TextStyle(
    fontSize: fontSize,
    color: color,
    fontWeight: fontWeight,
    fontFamily: 'monospace',
    fontFeatures: const [FontFeature.tabularFigures()],
    letterSpacing: 0.2,
  );
}

/// Geometric OpenCaptions brand mark matching `site/icon.png`.
class StudioBrandMark extends StatelessWidget {
  const StudioBrandMark({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _BrandMarkPainter(),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final bgRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(s * 0.24),
    );
    canvas.drawRRect(bgRect, Paint()..color = const Color(0xFF1C1C21));
    canvas.drawRRect(
      bgRect.deflate(0.5),
      Paint()
        ..color = StudioColors.borderStrong
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final bone = Paint()..color = StudioColors.textPrimary;
    final muted = Paint()..color = StudioColors.textSecondary.withValues(alpha: 0.72);
    final accent = Paint()..color = StudioColors.accent;

    // Top row: short bone bar + vermilion active word block
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.19, s * 0.28, s * 0.28, s * 0.12),
        Radius.circular(s * 0.045),
      ),
      bone,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.51, s * 0.28, s * 0.29, s * 0.12),
        Radius.circular(s * 0.045),
      ),
      accent,
    );
    // Middle hero bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.19, s * 0.45, s * 0.49, s * 0.125),
        Radius.circular(s * 0.045),
      ),
      bone,
    );
    // Playhead needle tick
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.73, s * 0.40, s * 0.055, s * 0.22),
        Radius.circular(s * 0.025),
      ),
      accent,
    );
    // Bottom secondary bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.19, s * 0.63, s * 0.34, s * 0.095),
        Radius.circular(s * 0.04),
      ),
      muted,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Restrained NLE capsule switch (28x16px, avoids loud Material orange walls).
class StudioToggle extends StatelessWidget {
  const StudioToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.tooltip,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final control = GestureDetector(
      onTap: () => onChanged(!value),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        width: 28,
        height: 16,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? StudioColors.accent : StudioColors.control,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: value ? StudioColors.accent : StudioColors.borderStrong,
            width: 1,
          ),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: value ? StudioColors.textPrimary : StudioColors.textMuted,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: control);
    }
    return control;
  }
}

/// Compact NLE slider wrapper for Inspector / Timeline controls.
class StudioSlider extends StatelessWidget {
  const StudioSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.activeColor = StudioColors.textPrimary,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2,
        activeTrackColor: activeColor,
        inactiveTrackColor: StudioColors.borderStrong,
        thumbColor: StudioColors.textPrimary,
        overlayColor: StudioColors.accent.withValues(alpha: 0.14),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
        trackShape: const RoundedRectSliderTrackShape(),
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    );
  }
}

/// Compact icon button tailored for dense 44px / 34px toolbars.
class StudioIconButton extends StatelessWidget {
  const StudioIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.size = 16,
    this.boxSize = 28,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;
  final double size;
  final double boxSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = active
        ? StudioColors.accent
        : (enabled ? StudioColors.textPrimary : StudioColors.textMuted.withValues(alpha: 0.45));

    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? StudioColors.accent.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(6),
          hoverColor: StudioColors.controlHover,
          child: Container(
            width: boxSize,
            height: boxSize,
            alignment: Alignment.center,
            decoration: active
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: StudioColors.accent.withValues(alpha: 0.45)),
                  )
                : null,
            child: Icon(icon, size: size, color: fg),
          ),
        ),
      ),
    );
  }
}

/// Subtle uppercase section label used inside dense NLE inspector groups.
class StudioSectionLabel extends StatelessWidget {
  const StudioSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: StudioColors.textSecondary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          trailing!,
        ],
      ],
    );
  }
}

/// Shared timecode formatter (MM:SS.ff at 30fps).
String formatTimecode(int ms, {int fps = 30}) {
  final clamped = ms.clamp(0, 35999999);
  final mins = (clamped ~/ 60000).toString().padLeft(2, '0');
  final secs = ((clamped % 60000) ~/ 1000).toString().padLeft(2, '0');
  final frame = (((clamped % 1000) * fps) ~/ 1000).toString().padLeft(2, '0');
  return '$mins:$secs:$frame';
}

/// Compact second label for time ruler ticks.
String formatRulerSec(int ms) {
  final secs = ms / 1000.0;
  if ((secs - secs.roundToDouble()).abs() < 0.01) {
    return '${secs.round()}s';
  }
  return '${secs.toStringAsFixed(1)}s';
}
