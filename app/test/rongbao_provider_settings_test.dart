import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_chat_service.dart';
import 'package:rongyin_app/rongbao/rongbao_provider_settings.dart';

class MemoryRongbaoApiKeyStore implements RongbaoApiKeyStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Rongbao provider configuration', () {
    late MemoryRongbaoApiKeyStore keyStore;
    late RongbaoProviderSettingsStore store;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      keyStore = MemoryRongbaoApiKeyStore();
      store = RongbaoProviderSettingsStore(keyStore: keyStore);
    });

    test('stores API key separately from ordinary preferences', () async {
      const config = RongbaoProviderConfig(
        providerName: '测试服务商',
        baseUrl: 'https://models.example/v1',
        model: 'example-chat',
      );

      await store.save(config: config, apiKey: 'secret-test-key');

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('rongbao.user_provider.settings.v1')!;
      expect(raw, contains('models.example'));
      expect(raw, isNot(contains('secret-test-key')));
      expect(keyStore.value, 'secret-test-key');
      expect((await store.loadConfig())?.model, 'example-chat');
    });

    test('rejects insecure HTTP endpoints before saving', () async {
      const config = RongbaoProviderConfig(
        providerName: '测试服务商',
        baseUrl: 'http://models.example/v1',
        model: 'example-chat',
      );

      await expectLater(
        store.save(config: config, apiKey: 'secret-test-key'),
        throwsA(isA<RongbaoProviderUnavailable>()),
      );
      expect(keyStore.value, isNull);
    });

    test('removes both settings and API key', () async {
      await store.save(
        config: const RongbaoProviderConfig(
          providerName: '测试服务商',
          baseUrl: 'https://models.example/v1',
          model: 'example-chat',
        ),
        apiKey: 'secret-test-key',
      );

      await store.clear();

      expect(await store.loadConfig(), isNull);
      expect(await store.hasApiKey(), isFalse);
    });
  });

  group('Rongbao user API adapter', () {
    test('sends app-owned system rules and parses compatible replies', () async {
      http.BaseRequest? capturedRequest;
      final client = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': '你好，我是绒宝。'}
              }
            ]
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final provider = RongbaoUserApiProvider(
        config: const RongbaoProviderConfig(
          providerName: '测试服务商',
          baseUrl: 'https://models.example/v1/',
          model: 'example-chat',
        ),
        apiKey: 'secret-test-key',
        client: client,
      );

      final reply = await provider.generateReply(
        history: [
          RongbaoMessage(
            id: 'u1',
            role: RongbaoMessageRole.user,
            content: '你好',
            createdAt: DateTime.utc(2026, 12, 18),
          ),
        ],
        systemPrompt: '绒音固定角色规则',
      );

      expect(reply, '你好，我是绒宝。');
      expect(capturedRequest!.url.path, '/v1/chat/completions');
      expect(capturedRequest!.headers['authorization'], 'Bearer secret-test-key');
      final body = jsonDecode(capturedRequest!.body) as Map<String, dynamic>;
      expect(body['model'], 'example-chat');
      expect((body['messages'] as List).first['role'], 'system');
      expect((body['messages'] as List).first['content'], '绒音固定角色规则');
      provider.close();
    });

    test('rejects empty or malformed model replies', () async {
      final provider = RongbaoUserApiProvider(
        config: const RongbaoProviderConfig(
          providerName: '测试服务商',
          baseUrl: 'https://models.example/v1',
          model: 'example-chat',
        ),
        apiKey: 'secret-test-key',
        client: MockClient((_) async => http.Response(
              jsonEncode({'choices': []}),
              200,
            )),
      );

      await expectLater(
        provider.generateReply(
          history: const [],
          systemPrompt: '绒音固定规则',
        ),
        throwsA(isA<RongbaoProviderUnavailable>()),
      );
      provider.close();
    });
  });
}
