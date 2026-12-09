import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rongyin_app/visual/rongyin_background.dart';
import 'package:rongyin_app/visual/visual_settings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full-screen background follows light and dark theme changes',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'visual.meteor.enabled': false,
    });

    final settings = VisualSettingsController();
    addTearDown(settings.dispose);
    await settings.load();

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.expand(
          child: RongYinBackground(settings: settings),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == const Color(0xFF000000),
      ),
      findsOneWidget,
    );

    await settings.setThemeMode('light');
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == const Color(0xFFFFFFFF),
      ),
      findsOneWidget,
    );

    await settings.setThemeMode('dark');
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == const Color(0xFF000000),
      ),
      findsOneWidget,
    );
  });
}
