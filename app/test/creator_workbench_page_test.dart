import 'dart:convert';

// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/creator/creator_workbench_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('workbench edits are autosaved to local project storage', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CreatorWorkbenchPage()),
      ),
    );
    await tester.pumpAndSettle();

    // Open the production tools before clearing the drum pattern.
    await tester.tap(find.text('制作工具'));
    await tester.pumpAndSettle();

    // Clearing the drum pattern is a visible user edit and should autosave.
    await tester.tap(find.text('清空'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('rongyin.creator.project.v1');
    expect(raw, isNotNull);
    final project = jsonDecode(raw!) as Map<String, dynamic>;
    expect((project['beat'] as List).every((row) => (row as List).every((step) => step == false)), isTrue);
  });
}
