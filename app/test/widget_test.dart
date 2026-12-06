import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/main.dart';
import 'package:rongyin_app/visual/visual_settings_controller.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('gravity offset is clamped and follows device tilt', () {
    final offset = MotionOffset.fromAcceleration(4.9, -19.6);
    expect(offset.dx, closeTo(-17, 0.001));
    expect(offset.dy, closeTo(34, 0.001));

    final clamped = MotionOffset.fromAcceleration(40, -40);
    expect(clamped.dx, closeTo(-34, 0.001));
    expect(clamped.dy, closeTo(34, 0.001));
  });

  test('motion setting persists and sensor stops when disabled', () async {
    final events = StreamController<AccelerometerEvent>();
    final settings = VisualSettingsController(
      sensorStreamFactory: () => events.stream,
    );
    await settings.load();

    expect(settings.motionEnabled, isFalse);
    await settings.setMotionEnabled(true);
    expect(settings.motionEnabled, isTrue);
    expect(settings.motionStatus, contains('连接'));

    events.add(AccelerometerEvent(4.9, 0, 9.8, DateTime.now()));
    await Future<void>.delayed(Duration.zero);
    expect(settings.hasSensorData, isTrue);
    expect(settings.motionStatus, '重力感应已连接。');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(settings.motionOffset.dx, lessThan(0));

    await settings.setMotionEnabled(false);
    expect(settings.motionEnabled, isFalse);
    expect(settings.motionOffset, Offset.zero);
    expect(settings.motionStatus, '重力感应已关闭，设置已保存。');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('visual.motion.enabled'), isFalse);

    settings.dispose();
    await events.close();
  });

  test('sensor errors do not silently turn off the saved gravity preference', () async {
    final events = StreamController<AccelerometerEvent>();
    final settings = VisualSettingsController(
      sensorStreamFactory: () => events.stream,
    );
    await settings.load();
    await settings.setMotionEnabled(true);

    events.addError(StateError('sensor unavailable'));
    await Future<void>.delayed(Duration.zero);

    expect(settings.motionEnabled, isTrue);
    expect(settings.hasSensorData, isFalse);
    expect(settings.motionStatus, contains('连接失败'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('visual.motion.enabled'), isTrue);

    settings.dispose();
    await events.close();
  });

  test('mask preference can be toggled and persists locally', () async {
    final settings = VisualSettingsController();
    await settings.load();
    expect(settings.maskEnabled, isTrue);
    await settings.setMaskEnabled(false);
    expect(settings.maskEnabled, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('visual.mask.enabled'), isFalse);
    settings.dispose();

    final restored = VisualSettingsController();
    await restored.load();
    expect(restored.maskEnabled, isFalse);
    restored.dispose();
  });

  test('visual settings are restored from local preferences', () async {
    SharedPreferences.setMockInitialValues({
      'visual.motion.enabled': true,
      'visual.meteor.enabled': false,
      'visual.parallax.enabled': false,
      'visual.reduce_motion': true,
      'visual.theme': 'light',
    });
    final settings = VisualSettingsController();
    await settings.load();

    expect(settings.motionEnabled, isTrue);
    expect(settings.meteorEnabled, isFalse);
    expect(settings.parallaxEnabled, isFalse);
    expect(settings.reduceMotion, isTrue);
    expect(settings.themeMode, 'light');
    expect(settings.maskEnabled, isTrue);
    expect(settings.motionOffset, Offset.zero);

    settings.dispose();
  });


  test('custom colors and opacity values persist locally and are clamped', () async {
    final settings = VisualSettingsController();
    await settings.load();
    await settings.setCustomColor('primary', const Color(0xFF12ABEF));
    await settings.setCustomColor('surface', const Color(0xFF202830));
    await settings.setCustomColor('text', const Color(0xFFF0E0D0));
    await settings.setOpacity('card', 0.63);
    await settings.setOpacity('navigation', 1.2);
    await settings.setOpacity('player', 0.41);
    await settings.setOpacity('mask', 0.9);

    expect(settings.primaryColor, const Color(0xFF12ABEF));
    expect(settings.surfaceColor, const Color(0xFF202830));
    expect(settings.textColor, const Color(0xFFF0E0D0));
    expect(settings.cardOpacity, closeTo(0.63, 0.001));
    expect(settings.navigationOpacity, 1.0);
    expect(settings.playerOpacity, closeTo(0.41, 0.001));
    expect(settings.maskOpacity, 0.85);

    settings.dispose();
    final restored = VisualSettingsController();
    await restored.load();
    expect(restored.primaryColor, const Color(0xFF12ABEF));
    expect(restored.surfaceColor, const Color(0xFF202830));
    expect(restored.textColor, const Color(0xFFF0E0D0));
    expect(restored.cardOpacity, closeTo(0.63, 0.001));
    expect(restored.navigationOpacity, 1.0);
    expect(restored.playerOpacity, closeTo(0.41, 0.001));
    expect(restored.maskOpacity, 0.85);
    await restored.resetThemeCustomization();
    expect(restored.primaryColor, const Color(0xFF5946C8));
    expect(restored.cardOpacity, 1.0);
    restored.dispose();
  });

  testWidgets('pure black and pure white themes apply to the full Material surface', (tester) async {
    SharedPreferences.setMockInitialValues({'visual.meteor.enabled': false});
    await tester.pumpWidget(const RongYinApp(previewMode: true));
    await tester.pump(const Duration(milliseconds: 550));

    var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(app.theme!.colorScheme.surface, const Color(0xFF000000));

    await tester.tap(find.byTooltip('外观与效果'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text('纯白'));
    await tester.pump();

    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
    expect(app.theme!.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(app.theme!.cardTheme.color, const Color(0xFFFFFFFF));

    await tester.tap(find.text('纯黑'));
    await tester.pump();
    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(app.theme!.colorScheme.surface, const Color(0xFF000000));
  });

  testWidgets('app opens visual settings and previews the unified mask',
      (tester) async {
    // Use bounded pumps because the visual background has a repeating meteor animation.
    SharedPreferences.setMockInitialValues({'visual.meteor.enabled': false});
    await tester.pumpWidget(RongYinApp(authenticate: (_) async => 'test-admin-token'));
    await tester.pump(const Duration(milliseconds: 550));

    expect(find.text('欢迎回到绒音'), findsOneWidget);
    expect(find.text('注册暂未开放'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'test-admin-key');
    await tester.tap(find.text('管理员登录'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('绒音'), findsOneWidget);
    expect(find.text('让音乐，自由生长。'), findsOneWidget);

    await tester.tap(find.text('社区'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Furry 社区'), findsWidgets);

    await tester.tap(find.byTooltip('外观与效果'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('外观与效果'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('重力感应'),
      320,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('重力感应'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('预览蒙版效果'),
      320,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('统一窗口蒙版'), findsOneWidget);

    await tester.ensureVisible(find.text('预览蒙版效果'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('启用蒙版效果'), findsOneWidget);
    final maskSwitch = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '启用蒙版效果'));
    expect(maskSwitch.value, isTrue);
    await tester.tap(find.text('启用蒙版效果'));
    await tester.pump();
    await tester.tap(find.text('预览蒙版效果'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('统一蒙版预览'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.tap(find.text('关闭'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('启用蒙版效果'));
    await tester.pump();
    await tester.tap(find.text('预览蒙版效果'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BackdropFilter), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('统一蒙版预览'), findsNothing);
  });

  testWidgets('preview mode can be exited and does not leave a permanent banner',
      (tester) async {
    SharedPreferences.setMockInitialValues({'visual.meteor.enabled': false});
    await tester.pumpWidget(const RongYinApp(previewMode: true));
    await tester.pump(const Duration(milliseconds: 550));

    expect(find.text('欢迎回到绒音'), findsNothing);
    expect(find.text('内部预览模式 · 登录服务与云端数据尚未接入'), findsNothing);
    expect(find.byTooltip('退出预览模式'), findsOneWidget);

    await tester.tap(find.byTooltip('退出预览模式'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('欢迎回到绒音'), findsOneWidget);
    expect(find.byTooltip('退出预览模式'), findsNothing);
  });

  testWidgets('wide windows use a navigation rail and narrow windows use bottom navigation',
      (tester) async {
    SharedPreferences.setMockInitialValues({'visual.meteor.enabled': false});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const RongYinApp(previewMode: true));
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    tester.view.physicalSize = const Size(400, 800);
    await tester.pump();
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
