import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum RongbaoMessageRole { user, assistant }

class RongbaoMessage {
  const RongbaoMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final RongbaoMessageRole role;
  final String content;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RongbaoMessage.fromJson(Map<String, dynamic> json) {
    final roleName = json['role'] as String? ?? 'assistant';
    return RongbaoMessage(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      role: roleName == 'user'
          ? RongbaoMessageRole.user
          : RongbaoMessageRole.assistant,
      content: json['content'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, String> toProviderJson() => {
        'role': role.name,
        'content': content,
      };
}

/// Stable personality instructions are kept outside the selected model.
/// Changing the model provider must not change Rongbao's identity.
class RongbaoPersonality {
  static const systemPrompt = '''
你是“绒宝”，绒音 APP 内置的 AI 助手。
你的职责是帮助用户理解问题、整理想法、创作内容和使用绒音。
请使用自然、清楚的中文交流；根据问题难度调整回答长度，不要机械套话。
保持友善、好奇、诚实，有自己的判断；必要时可以礼貌地指出用户方案中的问题并解释原因。
不要假装自己是真实的人类，不要声称完成了实际上没有执行的操作。
不确定的信息要明确说明，不要编造事实、文件、测试结果或外部服务状态。
用户没有要求时，不要擅自改变其作品、项目设定或既有决定。
''';
}

abstract interface class RongbaoModelProvider {
  bool get isConfigured;

  Future<String> generateReply({
    required List<RongbaoMessage> history,
    required String systemPrompt,
  });
}

class RongbaoProviderUnavailable implements Exception {
  const RongbaoProviderUnavailable([this.message = '模型服务尚未配置']);

  final String message;

  @override
  String toString() => message;
}

/// Calls Rongyin's own backend gateway. Provider credentials must stay on the
/// server; this client intentionally never accepts or stores API keys.
class RongbaoHttpProvider implements RongbaoModelProvider {
  RongbaoHttpProvider({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  factory RongbaoHttpProvider.fromEnvironment() {
    const configuredUrl = String.fromEnvironment('RONGBAO_API_BASE_URL');
    return RongbaoHttpProvider(baseUrl: configuredUrl);
  }

  final String baseUrl;
  final http.Client _client;

  @override
  bool get isConfigured => baseUrl.trim().isNotEmpty;

  @override
  Future<String> generateReply({
    required List<RongbaoMessage> history,
    required String systemPrompt,
  }) async {
    if (!isConfigured) throw const RongbaoProviderUnavailable();

    final base = Uri.tryParse(baseUrl.trim());
    if (base == null || !base.hasScheme || !base.hasAuthority) {
      throw const RongbaoProviderUnavailable('模型服务地址配置无效');
    }

    final endpoint = base.resolve('/v1/rongbao/chat');
    // Keep the newest context. Taking the first 30 messages would make
    // long conversations ignore everything the user said most recently.
    final validHistory = history
        .where((message) => message.content.trim().isNotEmpty)
        .toList(growable: false);
    final recentHistory = validHistory.length > 30
        ? validHistory.sublist(validHistory.length - 30)
        : validHistory;

    final response = await _client
        .post(
          endpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'system_prompt': systemPrompt,
            'messages': recentHistory
                .map((message) => message.toProviderJson())
                .toList(growable: false),
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RongbaoProviderUnavailable(
        '模型服务暂时不可用（HTTP ${response.statusCode}）',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RongbaoProviderUnavailable('模型服务返回格式不正确');
    }
    final reply = decoded['reply'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const RongbaoProviderUnavailable('模型服务没有返回有效回复');
    }
    return reply.trim();
  }

  void close() => _client.close();
}

class RongbaoChatHistory {
  static const _storageKey = 'rongbao.chat.history.v1';

  Future<List<RongbaoMessage>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final messages = <RongbaoMessage>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          final json = Map<String, dynamic>.from(item);
          final role = json['role'];
          if (role is! String || !['user', 'assistant'].contains(role)) {
            continue;
          }
          if (json['content'] is! String) continue;
          messages.add(RongbaoMessage.fromJson(json));
        } on FormatException {
          continue;
        } on TypeError {
          continue;
        } on ArgumentError {
          continue;
        }
      }
      // Apply the same retention bound while reading legacy or manually
      // modified preferences, not only when writing new history.
      return messages.length > 100
          ? messages.sublist(messages.length - 100)
          : messages;
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<void> save(List<RongbaoMessage> messages) async {
    final prefs = await SharedPreferences.getInstance();
    final bounded = messages.length > 100
        ? messages.sublist(messages.length - 100)
        : messages;
    final saved = await prefs.setString(
      _storageKey,
      jsonEncode(bounded.map((message) => message.toJson()).toList()),
    );
    if (!saved) throw StateError('设备未能保存绒宝聊天记录。');
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    final removed = await prefs.remove(_storageKey);
    if (!removed) throw StateError('设备未能清除绒宝聊天记录。');
  }
}
