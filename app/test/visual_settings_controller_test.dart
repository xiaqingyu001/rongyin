import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/visual/visual_settings_controller.dart';

void main() {
  group('MotionOffset', () {
    test('uses a stronger offset for a normal tilt', () {
      final offset = MotionOffset.fromAcceleration(4.9, -4.9);

      expect(offset.dx, closeTo(-31, 0.001));
      expect(offset.dy, closeTo(31, 0.001));
    });

    test('clamps extreme sensor readings to the configured maximum', () {
      final offset = MotionOffset.fromAcceleration(30, -30);

      expect(offset.dx, -62);
      expect(offset.dy, 62);
    });
  });
}
