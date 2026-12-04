import 'package:material_ui/material_ui.dart';

import 'visual_settings_controller.dart';

class RongYinBackground extends StatefulWidget {
  const RongYinBackground({required this.settings, super.key});

  final VisualSettingsController settings;

  @override
  State<RongYinBackground> createState() => _RongYinBackgroundState();
}

class _RongYinBackgroundState extends State<RongYinBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _meteorAnimation;

  @override
  void initState() {
    super.initState();
    _meteorAnimation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    widget.settings.addListener(_syncAnimation);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant RongYinBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      oldWidget.settings.removeListener(_syncAnimation);
      widget.settings.addListener(_syncAnimation);
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (!mounted) return;
    if (widget.settings.meteorEnabled && !widget.settings.reduceMotion) {
      if (!_meteorAnimation.isAnimating) _meteorAnimation.repeat();
    } else {
      _meteorAnimation.stop();
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncAnimation);
    _meteorAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _meteorAnimation,
          widget.settings,
          widget.settings.motionOffsetListenable,
        ]),
        builder: (context, _) => CustomPaint(
          painter: _StarFieldPainter(
            offset: widget.settings.motionOffset,
            meteorProgress: _meteorAnimation.value,
            meteorEnabled:
                widget.settings.meteorEnabled && !widget.settings.reduceMotion,
            lightMode: widget.settings.themeMode == 'light',
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _StarFieldPainter extends CustomPainter {
  const _StarFieldPainter({
    required this.offset,
    required this.meteorProgress,
    required this.meteorEnabled,
    required this.lightMode,
  });

  final Offset offset;
  final double meteorProgress;
  final bool meteorEnabled;
  final bool lightMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (offset != Offset.zero) {
      final glowRect = Rect.fromCenter(
        center: Offset(
          size.width * 0.5 + offset.dx * 1.15,
          size.height * 0.34 + offset.dy * 1.15,
        ),
        width: size.width * 0.82,
        height: size.height * 0.54,
      );
      final glowColor = lightMode
          ? const Color(0xFF8BA9D8)
          : const Color(0xFF557FC4);
      canvas.drawOval(
        glowRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glowColor.withValues(alpha: lightMode ? 0.09 : 0.13),
              glowColor.withValues(alpha: 0),
            ],
          ).createShader(glowRect),
      );
    }

    final starPaint = Paint()
      ..color = (lightMode ? const Color(0xFF536783) : Colors.white)
          .withValues(alpha: lightMode ? 0.16 : 0.34);
    for (var index = 0; index < 54; index++) {
      final x = ((index * 173 + 41) % 997) / 997 * size.width;
      final y = ((index * 293 + 17) % 991) / 991 * size.height;
      final radius = 0.55 + (index % 4) * 0.28;
      canvas.drawCircle(
        Offset(x + offset.dx * (0.75 + (index % 3) * 0.20),
            y + offset.dy * (0.75 + (index % 3) * 0.20)),
        radius,
        starPaint,
      );
    }

    if (meteorEnabled && size.width > 0 && size.height > 0) {
      final progress = meteorProgress;
      final start = Offset(
        size.width * (0.08 + progress * 0.95),
        size.height * (0.04 + progress * 0.34),
      );
      final end = Offset(start.dx - 54, start.dy - 22);
      final meteorPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            (lightMode ? const Color(0xFF526A91) : const Color(0xFFDCE8FF))
                .withValues(alpha: 0.0),
            (lightMode ? const Color(0xFF526A91) : const Color(0xFFDCE8FF))
                .withValues(alpha: 0.85),
          ],
        ).createShader(Rect.fromPoints(end, start))
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(end, start, meteorPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarFieldPainter oldDelegate) =>
      oldDelegate.offset != offset ||
      oldDelegate.meteorProgress != meteorProgress ||
      oldDelegate.meteorEnabled != meteorEnabled ||
      oldDelegate.lightMode != lightMode;
}
