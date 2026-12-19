import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'rongbao_chat_service.dart';

/// Non-secret provider settings are stored in preferences. The API key is
/// stored separately in the platform secure credential store.
class RongbaoProviderConfig {
  const RongbaoProviderConfig({
    required this.providerName,
    required this.baseUrl,
    required this.model,
  });

  final String providerName;
  final String baseUrl;
  final String model;

  Map<String, Object?> toJson() => {
        'providerName': providerName,
        'baseUrl': baseUrl,
        'model': model,
      };

  factory RongbaoProviderConfig.fromJson(Map<String, dynamic> json) {
    return RongbaoProviderConfig(
      providerName: json['providerName'] as String? ?? '自定义服务商',
      baseUrl: json['baseUrl'] as String? ?? '',
      model: json['model'] as String? ?? '',
    );
  }
}

abstract interface class RongbaoApiKeyStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureRongbaoApiKeyStore implements RongbaoApiKeyStore {
  SecureRongbaoApiKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _keyName = 'rongbao.user_provider.api_key';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _keyName);

  @override
  Future<void> write(String value) =>
      _storage.write(key: _keyName, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _keyName);
}

class RongbaoProviderSettingsStore {
  RongbaoProviderSettingsStore({
    RongbaoApiKeyStore? keyStore,
  }) : _keyStore = keyStore ?? SecureRongbaoApiKeyStore();

  static const _settingsKey = 'rongbao.user_provider.settings.v1';
  final RongbaoApiKeyStore _keyStore;

  Future<RongbaoProviderConfig?> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final config = RongbaoProviderConfig.fromJson(decoded);
      if (config.baseUrl.trim().isEmpty || config.model.trim().isEmpty) {
        return null;
      }
      return config;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<bool> hasApiKey() async =>
      (await _keyStore.read())?.trim().isNotEmpty ?? false;

  Future<void> save({
    required RongbaoProviderConfig config,
    String? apiKey,
  }) async {
    _validateConfig(config);
    final key = apiKey?.trim() ?? '';
    if (key.isNotEmpty) {
      await _keyStore.write(key);
    }
    if (!await hasApiKey()) {
      throw const RongbaoProviderUnavailable('请先填写 API Key。');
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _settingsKey,
      jsonEncode(config.toJson()),
    );
    if (!saved) {
      throw const RongbaoProviderUnavailable('模型配置保存失败，请检查设备存储空间。');
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_settingsKey);
    await _keyStore.delete();
  }

  Future<String> readApiKeyForRequest() async {
    final key = (await _keyStore.read())?.trim() ?? '';
    if (key.isEmpty) {
      throw const RongbaoProviderUnavailable('API Key 尚未配置。');
    }
    return key;
  }

  static void _validateConfig(RongbaoProviderConfig config) {
    final uri = Uri.tryParse(config.baseUrl.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const RongbaoProviderUnavailable(
        '接口地址必须是有效的 HTTPS 地址，不能包含账号密码、查询参数或片段。',
      );
    }
    if (config.model.trim().isEmpty || config.model.length > 128) {
      throw const RongbaoProviderUnavailable('模型名称不能为空，且不能超过 128 个字符。');
    }
    if (config.providerName.trim().isEmpty ||
        config.providerName.length > 60) {
      throw const RongbaoProviderUnavailable('服务商名称不能为空，且不能超过 60 个字符。');
    }
  }
}

/// Direct user-owned API adapter. It uses the Chat Completions-compatible
/// contract; the app's system prompt and output handling remain app-controlled.
class RongbaoUserApiProvider implements RongbaoModelProvider {
  RongbaoUserApiProvider({
    required this.config,
    required this.apiKey,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final RongbaoProviderConfig config;
  final String apiKey;
  final http.Client _client;

  @override
  bool get isConfigured =>
      config.baseUrl.trim().isNotEmpty &&
      config.model.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty;

  Uri get _endpoint {
    final base = Uri.parse(config.baseUrl.trim());
    final path = base.path.replaceFirst(RegExp(r'/+$'), '');
    return base.replace(path: '$path/chat/completions');
  }

  @override
  Future<String> generateReply({
    required List<RongbaoMessage> history,
    required String systemPrompt,
  }) async {
    if (!isConfigured) {
      throw const RongbaoProviderUnavailable('用户 API 配置不完整。');
    }

    final validHistory = history
        .where((message) => message.content.trim().isNotEmpty)
        .toList(growable: false);
    final recentHistory = validHistory.length > 30
        ? validHistory.sublist(validHistory.length - 30)
        : validHistory;

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      ...recentHistory.map((message) => message.toProviderJson()),
    ];

    final response = await _client
        .post(
          _endpoint,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': config.model.trim(),
            'messages': messages,
            'stream': false,
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RongbaoProviderUnavailable(
        '用户配置的模型服务返回 HTTP ${response.statusCode}，请检查接口地址、模型和账号额度。',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RongbaoProviderUnavailable('模型服务返回格式不正确。');
    }
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const RongbaoProviderUnavailable('模型服务没有返回有效候选回复。');
    }
    final message = (choices.first as Map)['message'];
    if (message is! Map) {
      throw const RongbaoProviderUnavailable('模型服务回复缺少 message 字段。');
    }
    final content = message['content'];
    final reply = content is String
        ? content
        : content is List
            ? content
                .whereType<Map>()
                .where((part) => part['type'] == 'text')
                .map((part) => part['text'])
                .whereType<String>()
                .join()
            : '';
    if (reply.trim().isEmpty) {
      throw const RongbaoProviderUnavailable('模型服务没有返回可显示的文本回复。');
    }
    return reply.trim();
  }

  void close() => _client.close();
}
