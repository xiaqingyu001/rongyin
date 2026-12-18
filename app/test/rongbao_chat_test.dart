import 'package:flutter_test/flutter_test.dart';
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

    test('round-trips mixed text and attachment metadata in one message', () {
      final original = RongbaoMessage(
        id: 'mixed-1',
        role: RongbaoMessageRole.user,
        content: '看看这个文件',
        createdAt: DateTime.utc(2026, 12, 18),
        attachments: const [
          RongbaoAttachment(
            id: 'file-1',
            name: 'photo.png',
            extension: 'png',
            sizeBytes: 2048,
            localPath: '/local/photo.png',
            mimeType: 'image/png',
          ),
        ],
      );

      final restored = RongbaoMessage.fromJson(original.toJson());
      expect(restored.content, '看看这个文件');
      expect(restored.attachments, hasLength(1));
      expect(restored.attachments.single.name, 'photo.png');
      expect(restored.attachments.single.sizeBytes, 2048);
      expect(restored.attachments.single.mimeType, 'image/png');
    });

    test('reads older messages without an attachments field', () {
      final restored = RongbaoMessage.fromJson({
        'id': 'old-1',
        'role': 'user',
        'content': '旧消息',
        'createdAt': '2026-12-17T00:00:00.000Z',
      });
      expect(restored.content, '旧消息');
      expect(restored.attachments, isEmpty);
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
