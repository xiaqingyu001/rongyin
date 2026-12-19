import 'dart:convert';

/// The app-owned response contract for Rongbao.
///
/// Model output is untrusted input. Only validated fields are exposed to the UI;
/// actions remain disabled until a separately permissioned action registry exists.
enum RongbaoEmotion {
  neutral,
  happy,
  sad,
  angry,
  curious,
  shy,
  thinking,
}

enum RongbaoTurnState {
  finished,
  continuing,
}

class RongbaoAIResponse {
  const RongbaoAIResponse({
    required this.reply,
    required this.emotion,
    required this.action,
    required this.voiceText,
    required this.turnState,
    required this.usedStructuredOutput,
  });

  static const int maxTextLength = 12000;

  static const String systemPrompt = '''
【绒音统一回复协议】
你必须将每次回复输出为一个 JSON 对象，不要使用 Markdown 代码围栏。
字段必须为：
{
  "reply": "给用户看的回复文字",
  "emotion": "neutral|happy|sad|angry|curious|shy|thinking",
  "action": "none",
  "voice_text": "适合语音朗读的文字",
  "turn_state": "finished|continuing"
}
规则：
1. reply 是主要回复内容，必须是非空字符串。
2. emotion 只能使用列出的值；无法判断时使用 neutral。
3. action 当前只能是 none。不得自行编造或请求执行应用操作。
4. voice_text 应与 reply 语义一致；不需要朗读的内容可省略为空字符串。
5. turn_state 通常使用 finished；只有明确需要继续输出时才使用 continuing。
6. 不要在 JSON 对象之外输出解释、前缀或后缀。
''';

  final String reply;
  final RongbaoEmotion emotion;

  /// Currently always constrained to "none". App actions will be introduced
  /// only through an explicit local permission and allow-list layer.
  final String action;

  final String voiceText;
  final RongbaoTurnState turnState;
  final bool usedStructuredOutput;

  static RongbaoAIResponse parse(String raw) {
    final source = raw.trim();
    if (source.isEmpty) {
      throw const FormatException('模型回复为空。');
    }

    final jsonSource = _unwrapFence(source);
    Object? decoded;
    try {
      decoded = jsonDecode(jsonSource);
    } on FormatException {
      // Compatibility fallback: older models may ignore the JSON instruction.
      // Plain text is displayed as text only; it can never invoke an action.
      return _plainText(source);
    }

    if (decoded is! Map) {
      return _plainText(source);
    }

    final replyValue = decoded['reply'];
    if (replyValue is! String || replyValue.trim().isEmpty) {
      throw const FormatException('结构化回复缺少有效的 reply 字段。');
    }
    final reply = _limit(replyValue.trim());

    final emotionValue = decoded['emotion'];
    final emotion = RongbaoEmotion.values.firstWhere(
      (value) => value.name == emotionValue,
      orElse: () => RongbaoEmotion.neutral,
    );

    final voiceValue = decoded['voice_text'];
    final voiceText = voiceValue is String && voiceValue.trim().isNotEmpty
        ? _limit(voiceValue.trim())
        : reply;

    final turnValue = decoded['turn_state'];
    final turnState = turnValue == 'continuing'
        ? RongbaoTurnState.continuing
        : RongbaoTurnState.finished;

    // No model-provided action is trusted. This release only accepts "none".
    return RongbaoAIResponse(
      reply: reply,
      emotion: emotion,
      action: 'none',
      voiceText: voiceText,
      turnState: turnState,
      usedStructuredOutput: true,
    );
  }

  static RongbaoAIResponse _plainText(String text) {
    final safeText = _limit(text);
    return RongbaoAIResponse(
      reply: safeText,
      emotion: RongbaoEmotion.neutral,
      action: 'none',
      voiceText: safeText,
      turnState: RongbaoTurnState.finished,
      usedStructuredOutput: false,
    );
  }

  static String _unwrapFence(String source) {
    final match = RegExp(
      r'^\x60\x60\x60(?:json)?\s*([\s\S]*?)\s*\x60\x60\x60$',
      caseSensitive: false,
    ).firstMatch(source);
    return match?.group(1)?.trim() ?? source;
  }

  static String _limit(String value) {
    if (value.length > maxTextLength) {
      throw const FormatException('模型回复超过应用允许的长度。');
    }
    return value;
  }
}
