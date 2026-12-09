import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/visual/visual_settings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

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

  group('VisualSettingsController motion persistence', () {
    test('restores the enabled state after recreating the controller', () async {
      final events = StreamController<AccelerometerEvent>.broadcast();
      final first = VisualSettingsController(
        sensorStreamFactory: () => events.stream,
      );
      await first.load();

      await first.setMotionEnabled(true);
      expect(first.motionEnabled, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool('visual.motion.enabled'),
        isTrue,
      );
      first.dispose();

      final restored = VisualSettingsController(
        sensorStreamFactory: () => events.stream,
      );
      await restored.load();
      expect(restored.motionEnabled, isTrue);

      await restored.setMotionEnabled(false);
      expect(
        (await SharedPreferences.getInstance()).getBool('visual.motion.enabled'),
        isFalse,
      );
      restored.dispose();
      await events.close();
    });

    test('keeps motion enabled preference when reduced motion pauses sensor', () async {
      final events = StreamController<AccelerometerEvent>.broadcast();
      final controller = VisualSettingsController(
        sensorStreamFactory: () => events.stream,
      );
      await controller.load();

      await controller.setMotionEnabled(true);
      await controller.setReduceMotion(true);

      expect(controller.motionEnabled, isTrue);
      expect(controller.reduceMotion, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool('visual.motion.enabled'),
        isTrue,
      );
      expect(
        (await SharedPreferences.getInstance()).getBool('visual.reduce_motion'),
        isTrue,
      );

      controller.dispose();
      await events.close();
    });
  });

  group('VisualSettingsController opacity', () {
    test('allows the mask opacity range configured by its slider', () async {
      final controller = VisualSettingsController();
      await controller.load();

      await controller.setOpacity('mask', 0.15);
      expect(controller.maskOpacity, 0.15);

      await controller.setOpacity('mask', 0.85);
      expect(controller.maskOpacity, 0.85);

      controller.dispose();
    });

    test('keeps card opacity minimum at 0.25', () async {
      final controller = VisualSettingsController();
      await controller.load();

      await controller.setOpacity('card', 0.1);
      expect(controller.cardOpacity, 0.25);

      controller.dispose();
    });
  });
}
