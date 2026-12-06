import 'dart:math' as math;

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
    if (size.width <= 0 || size.height <= 0) return;

    // A deterministic star field keeps the background stable between frames.
    // Each depth layer responds differently to the accelerometer offset.
    final starColor =
        lightMode ? const Color(0xFF58658B) : const Color(0xFFDDE5FF);
    for (var index = 0; index < 56; index++) {
      final xSeed = (index * 0.61803398875) % 1;
      final ySeed = (index * 0.75487766625 + 0.17) % 1;
      final depth = 0.18 + (index % 5) * 0.16;
      final point = Offset(
        (xSeed * size.width + offset.dx * depth) % size.width,
        (ySeed * size.height + offset.dy * depth) % size.height,
      );
      final pulse = meteorEnabled
          ? 0.72 + 0.28 * math.sin(meteorProgress * math.pi * 2 + index)
          : 0.82;
      final radius = index % 11 == 0 ? 1.65 : 0.85 + (index % 3) * 0.22;
      final paint = Paint()
        ..color = starColor.withValues(
          alpha: (0.16 + (index % 4) * 0.055) * pulse,
        );
      canvas.drawCircle(point, radius, paint);

      if (index % 11 == 0) {
        final rayPaint = Paint()
          ..color = starColor.withValues(alpha: 0.18 * pulse)
          ..strokeWidth = 0.7
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          point.translate(-3.2, 0),
          point.translate(3.2, 0),
          rayPaint,
        );
        canvas.drawLine(
          point.translate(0, -3.2),
          point.translate(0, 3.2),
          rayPaint,
        );
      }
    }

    if (meteorEnabled) {
      final progress = meteorProgress;
      final start = Offset(
        size.width * (0.08 + progress * 0.95),
        size.height * (0.04 + progress * 0.34),
      );
      final end = Offset(start.dx - 54, start.dy - 22);
      final meteorPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            starColor.withValues(alpha: 0.0),
            starColor.withValues(alpha: 0.85),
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
