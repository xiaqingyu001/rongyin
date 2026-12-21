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
  int _meteorCycle = 0;
  double _lastMeteorProgress = 0;
  late List<_MeteorEvent> _meteorEvents;

  @override
  void initState() {
    super.initState();
    _meteorAnimation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_trackMeteorCycle);
    _meteorEvents = _createMeteorEvents(_meteorCycle);
    widget.settings.addListener(_syncAnimation);
    _syncAnimation();
  }

  void _trackMeteorCycle() {
    final progress = _meteorAnimation.value;
    if (progress + 0.5 < _lastMeteorProgress) {
      _meteorCycle++;
      _meteorEvents = _createMeteorEvents(_meteorCycle);
    }
    _lastMeteorProgress = progress;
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
    _meteorAnimation.removeListener(_trackMeteorCycle);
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
        builder: (context, _) => ColoredBox(
          // Paint the opaque theme surface first. CustomPaint must be above
          // this layer; placing the surface inside CustomPaint would cover
          // the stars, meteors, and accelerometer-driven parallax.
          color: widget.settings.surfaceColor,
          child: CustomPaint(
            painter: _StarFieldPainter(
              offset: widget.settings.motionOffset,
              meteorProgress: _meteorAnimation.value,
              meteorCycle: _meteorCycle,
              meteorEvents: _meteorEvents,
              meteorEnabled:
                  widget.settings.meteorEnabled && !widget.settings.reduceMotion,
              lightMode: widget.settings.themeMode == 'light',
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _StarFieldPainter extends CustomPainter {
  const _StarFieldPainter({
    required this.offset,
    required this.meteorProgress,
    required this.meteorCycle,
    required this.meteorEvents,
    required this.meteorEnabled,
    required this.lightMode,
  });

  final Offset offset;
  final double meteorProgress;
  final int meteorCycle;
  final List<_MeteorEvent> meteorEvents;
  final bool meteorEnabled;
  final bool lightMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (lightMode) {
      _paintGarden(canvas, size);
      return;
    }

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
      _paintMeteors(canvas, size, starColor);
    }
  }

  void _paintGarden(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEAF5FF), Color(0xFFFFF5E6)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    final sunPaint = Paint()..color = const Color(0xFFFFD98A).withValues(alpha: 0.88);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.16), size.shortestSide * 0.075, sunPaint);

    final farHill = Path()
      ..moveTo(0, size.height * 0.62)
      ..cubicTo(size.width * 0.22, size.height * 0.43, size.width * 0.42, size.height * 0.68, size.width * 0.62, size.height * 0.54)
      ..cubicTo(size.width * 0.79, size.height * 0.43, size.width * 0.91, size.height * 0.55, size.width, size.height * 0.48)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(farHill, Paint()..color = const Color(0xFFB9DDB6));

    final nearHill = Path()
      ..moveTo(0, size.height * 0.76)
      ..cubicTo(size.width * 0.24, size.height * 0.60, size.width * 0.46, size.height * 0.83, size.width * 0.68, size.height * 0.68)
      ..cubicTo(size.width * 0.82, size.height * 0.59, size.width * 0.91, size.height * 0.70, size.width, size.height * 0.64)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(nearHill, Paint()..color = const Color(0xFF83BE8B));

    final trunk = Paint()..color = const Color(0xFF8A684B)..strokeWidth = 5..strokeCap = StrokeCap.round;
    final canopy = Paint()..color = const Color(0xFF4F9A68);
    for (final x in [0.12, 0.91]) {
      final base = Offset(size.width * x, size.height * 0.70);
      canvas.drawLine(base, base.translate(0, -size.height * 0.20), trunk);
      canvas.drawCircle(base.translate(-8, -size.height * 0.20), size.shortestSide * 0.055, canopy);
      canvas.drawCircle(base.translate(8, -size.height * 0.23), size.shortestSide * 0.060, Paint()..color = const Color(0xFF69AD72));
      canvas.drawCircle(base.translate(0, -size.height * 0.27), size.shortestSide * 0.064, canopy);
    }

    final stem = Paint()..color = const Color(0xFF397D50)..strokeWidth = 1.7..strokeCap = StrokeCap.round;
    final petals = [const Color(0xFFFFB6C8), const Color(0xFFFFD36E), const Color(0xFFC9B6FF), const Color(0xFFFFF2F0)];
    for (var i = 0; i < 22; i++) {
      final x = ((i * 0.173 + 0.035) % 1) * size.width;
      final y = size.height * (0.78 + (i % 4) * 0.045);
      final h = size.height * (0.035 + (i % 3) * 0.008);
      canvas.drawLine(Offset(x, y), Offset(x + (i.isEven ? 3 : -3), y - h), stem);
      final center = Offset(x + (i.isEven ? 3 : -3), y - h);
      final petalPaint = Paint()..color = petals[i % petals.length];
      for (var p = 0; p < 5; p++) {
        final angle = p * math.pi * 2 / 5;
        canvas.drawCircle(center.translate(math.cos(angle) * 3.4, math.sin(angle) * 3.4), 3.2, petalPaint);
      }
      canvas.drawCircle(center, 2.1, Paint()..color = const Color(0xFFFFD65C));
    }
  }

  void _paintMeteors(Canvas canvas, Size size, Color starColor) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final event in meteorEvents) {
      final elapsed = meteorProgress - event.start;
      if (elapsed < 0 || elapsed > event.duration) continue;

      final progress = (elapsed / event.duration).clamp(0.0, 1.0);
      final direction = Offset(
        math.cos(event.angle) * event.signX,
        math.sin(event.angle) * event.signY,
      );
      final origin = Offset(event.x * size.width, event.y * size.height);
      final travelDistance = size.longestSide * event.travel;
      final head = origin + direction * (travelDistance * progress);
      final tail = head - direction * (size.longestSide * event.tail);
      final meteorPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            starColor.withValues(alpha: 0),
            starColor.withValues(alpha: event.alpha * 0.45),
            starColor.withValues(alpha: event.alpha),
          ],
          stops: const [0, 0.72, 1],
        ).createShader(Rect.fromPoints(tail, head))
        ..strokeWidth = event.width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(tail, head, meteorPaint);
      canvas.drawCircle(
        head,
        event.width * 0.9,
        Paint()..color = starColor.withValues(alpha: event.alpha * 0.72),
      );
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _StarFieldPainter oldDelegate) =>
      oldDelegate.offset != offset ||
      oldDelegate.meteorProgress != meteorProgress ||
      oldDelegate.meteorCycle != meteorCycle ||
      oldDelegate.meteorEnabled != meteorEnabled ||
      oldDelegate.lightMode != lightMode;
}

List<_MeteorEvent> _createMeteorEvents(int cycle) {
  final random = math.Random(cycle);
  final events = <_MeteorEvent>[];
  final burst = random.nextDouble() < 0.24;

  if (burst) {
    final clusterStart = 0.18 + random.nextDouble() * 0.55;
    final count = 4 + random.nextInt(3);
    for (var index = 0; index < count; index++) {
      events.add(
        _MeteorEvent(
          start: clusterStart + random.nextDouble() * 0.10 - 0.05,
          duration: 0.15 + random.nextDouble() * 0.13,
          angle: 0.38 + random.nextDouble() * 0.78,
          signX: random.nextBool() ? 1 : -1,
          signY: random.nextBool() ? 1 : -1,
          travel: 0.20 + random.nextDouble() * 0.24,
          tail: 0.045 + random.nextDouble() * 0.055,
          width: 1.1 + random.nextDouble() * 1.2,
          alpha: 0.62 + random.nextDouble() * 0.32,
          x: random.nextDouble(),
          y: random.nextDouble(),
        ),
      );
    }
  } else {
    final count = 6 + random.nextInt(4);
    for (var index = 0; index < count; index++) {
      events.add(
        _MeteorEvent(
          start: random.nextDouble() * 0.94,
          duration: 0.10 + random.nextDouble() * 0.16,
          angle: 0.38 + random.nextDouble() * 0.78,
          signX: random.nextBool() ? 1 : -1,
          signY: random.nextBool() ? 1 : -1,
          travel: 0.16 + random.nextDouble() * 0.24,
          tail: 0.035 + random.nextDouble() * 0.055,
          width: 0.9 + random.nextDouble() * 1.2,
          alpha: 0.52 + random.nextDouble() * 0.36,
          x: random.nextDouble(),
          y: random.nextDouble(),
        ),
      );
    }
  }
  return List<_MeteorEvent>.unmodifiable(events);
}

class _MeteorEvent {
  const _MeteorEvent({
    required this.start,
    required this.duration,
    required this.angle,
    required this.signX,
    required this.signY,
    required this.travel,
    required this.tail,
    required this.width,
    required this.alpha,
    required this.x,
    required this.y,
  });

  final double start;
  final double duration;
  final double angle;
  final int signX;
  final int signY;
  final double travel;
  final double tail;
  final double width;
  final double alpha;
  final double x;
  final double y;
}
