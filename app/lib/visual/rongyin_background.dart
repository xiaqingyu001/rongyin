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
    // Pure black/white themes keep the page canvas completely uniform.
    // Only the explicitly enabled meteor animation is painted over it.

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
