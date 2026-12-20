import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/rongbao/rongbao_chat_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_chat_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  testWidgets('unconfigured Rongbao explains why a message cannot be sent', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RongbaoChatPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '你好，绒宝');
    await tester.tap(find.byTooltip('发送'));
    await tester.pump();

    expect(find.text('模型尚未连接 · 当前聊天界面与本地记录已就绪'), findsOneWidget);
    expect(find.text('绒宝的模型服务尚未接入，现在还不能发送消息。'), findsOneWidget);
  });

  group('Rongbao chat messages', () {
    test('round-trips message data', () {
      final original = RongbaoMessage(
        id: 'message-1',
        role: RongbaoMessageRole.user,
        content: '你好，绒宝',
        createdAt: DateTime.utc(2026, 12, 17),
      );

      final restored = RongbaoMessage.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.role, RongbaoMessageRole.user);
      expect(restored.content, original.content);
      expect(restored.createdAt, original.createdAt);
    });

    test('keeps Rongbao personality independent from the model provider', () {
      expect(RongbaoPersonality.systemPrompt, contains('你是“绒宝”'));
      expect(RongbaoPersonality.systemPrompt, contains('不要编造事实'));
    });
  });

  group('Rongbao provider gateway', () {
    test('reports an empty endpoint as not configured', () {
      final provider = RongbaoHttpProvider(baseUrl: '');
      expect(provider.isConfigured, isFalse);
      provider.close();
    });

    test('does not attempt a request when endpoint is missing', () async {
      final provider = RongbaoHttpProvider(baseUrl: '');
      expect(
        () => provider.generateReply(
          history: const [],
          systemPrompt: RongbaoPersonality.systemPrompt,
        ),
        throwsA(isA<RongbaoProviderUnavailable>()),
      );
      provider.close();
    });
  });

  group('Rongbao local chat history', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persists and clears chat messages on device', () async {
      final store = RongbaoChatHistory();
      final message = RongbaoMessage(
        id: 'local-1',
        role: RongbaoMessageRole.assistant,
        content: '我是绒宝。',
        createdAt: DateTime.utc(2026, 12, 17),
      );

      await store.save([message]);
      final loaded = await store.load();
      expect(loaded, hasLength(1));
      expect(loaded.single.content, '我是绒宝。');

      await store.clear();
      expect(await store.load(), isEmpty);
    });
  });
}
