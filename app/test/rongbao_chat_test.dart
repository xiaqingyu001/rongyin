import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_chat_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

    test('sends the newest 30 valid messages to the model', () async {
      Map<String, dynamic>? capturedBody;
      final client = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'reply': '收到最新上下文'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final provider = RongbaoHttpProvider(
        baseUrl: 'https://api.rongyin.example',
        client: client,
      );
      final history = List.generate(
        35,
        (index) => RongbaoMessage(
          id: 'message-$index',
          role: RongbaoMessageRole.user,
          content: '消息 $index',
          createdAt: DateTime.utc(2026, 12, 18).add(Duration(minutes: index)),
        ),
      );

      final reply = await provider.generateReply(
        history: history,
        systemPrompt: RongbaoPersonality.systemPrompt,
      );

      final sentMessages = capturedBody!['messages'] as List<dynamic>;
      expect(reply, '收到最新上下文');
      expect(sentMessages, hasLength(30));
      expect(sentMessages.first['content'], '消息 5');
      expect(sentMessages.last['content'], '消息 34');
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

    test('loads only the newest 100 messages from legacy storage', () async {
      final prefs = await SharedPreferences.getInstance();
      final legacyHistory = List.generate(
        105,
        (index) => {
          'id': 'message-$index',
          'role': 'user',
          'content': '消息 $index',
          'createdAt': DateTime.utc(2026, 12, 18)
              .add(Duration(minutes: index))
              .toIso8601String(),
        },
      );
      await prefs.setString('rongbao.chat.history.v1', jsonEncode(legacyHistory));

      final loaded = await RongbaoChatHistory().load();

      expect(loaded, hasLength(100));
      expect(loaded.first.id, 'message-5');
      expect(loaded.last.id, 'message-104');
    });

    test('skips malformed history entries without discarding valid messages', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'rongbao.chat.history.v1',
        jsonEncode([
          {
            'id': 'valid-1',
            'role': 'user',
            'content': '保留这条',
            'createdAt': DateTime.utc(2026, 12, 18).toIso8601String(),
          },
          {
            'id': 'broken',
            'role': 7,
            'content': '损坏记录',
          },
          {
            'id': 'valid-2',
            'role': 'assistant',
            'content': '这条也保留',
            'createdAt': DateTime.utc(2026, 12, 18).toIso8601String(),
          },
        ]),
      );

      final loaded = await RongbaoChatHistory().load();

      expect(loaded, hasLength(2));
      expect(loaded.map((message) => message.content), ['保留这条', '这条也保留']);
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
