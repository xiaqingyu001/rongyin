import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum RongbaoMessageRole { user, assistant }

/// Attachment metadata is stored separately from the binary file.
/// The current client stage only supports local selection and preview; it does
/// not claim that a file has been uploaded or inspected by the model.
class RongbaoAttachment {
  const RongbaoAttachment({
    required this.id,
    required this.name,
    required this.extension,
    required this.sizeBytes,
    required this.localPath,
    this.mimeType,
  });

  final String id;
  final String name;
  final String extension;
  final int sizeBytes;
  final String? localPath;
  final String? mimeType;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'extension': extension,
        'sizeBytes': sizeBytes,
        'localPath': localPath,
        'mimeType': mimeType,
        'availability': 'local_only',
      };

  factory RongbaoAttachment.fromJson(Map<String, dynamic> json) {
    return RongbaoAttachment(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '未命名附件',
      extension: json['extension'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      localPath: json['localPath'] as String?,
      mimeType: json['mimeType'] as String?,
    );
  }

  Map<String, Object?> toProviderJson() => {
        'id': id,
        'name': name,
        'extension': extension,
        'size_bytes': sizeBytes,
        'mime_type': mimeType,
        'availability': 'local_only',
      };
}

class RongbaoMessage {
  const RongbaoMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.attachments = const [],
  });

  final String id;
  final RongbaoMessageRole role;
  final String content;
  final DateTime createdAt;
  final List<RongbaoAttachment> attachments;

  Map<String, Object?> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'attachments': attachments.map((item) => item.toJson()).toList(),
      };

  factory RongbaoMessage.fromJson(Map<String, dynamic> json) {
    final roleName = json['role'] as String? ?? 'assistant';
    final rawAttachments = json['attachments'];
    return RongbaoMessage(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      role: roleName == 'user'
          ? RongbaoMessageRole.user
          : RongbaoMessageRole.assistant,
      content: json['content'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      attachments: rawAttachments is List
          ? rawAttachments
              .whereType<Map>()
              .map((item) => RongbaoAttachment.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
    );
  }

  Map<String, Object?> toProviderJson() => {
        'role': role.name,
        'content': content,
        if (attachments.isNotEmpty)
          'attachments': attachments.map((item) => item.toProviderJson()).toList(),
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

    // Attachment metadata is sent as part of the same message as its text.
    // Binary upload and multimodal inspection require a server endpoint that
    // has not yet been implemented; local_only attachments must not be treated
    // as uploaded or understood by the model.
    final endpoint = base.resolve('/v1/rongbao/chat');
    final response = await _client
        .post(
          endpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'system_prompt': systemPrompt,
            'messages': history
                .where((message) =>
                    message.content.trim().isNotEmpty ||
                    message.attachments.isNotEmpty)
                .toList()
                .take(30)
                .map((message) => message.toProviderJson())
                .toList(),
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
      return decoded
          .whereType<Map>()
          .map((item) => RongbaoMessage.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList();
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
    await prefs.setString(
      _storageKey,
      jsonEncode(bounded.map((message) => message.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
