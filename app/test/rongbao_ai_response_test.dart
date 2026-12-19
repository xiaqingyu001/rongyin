import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/rongbao/rongbao_ai_response.dart';

void main() {
  group('RongbaoAIResponse', () {
    test('parses the app-owned structured response', () {
      final response = RongbaoAIResponse.parse(jsonEncode({
        'reply': '你好，我是绒宝。',
        'emotion': 'happy',
        'action': 'none',
        'voice_text': '你好。',
        'turn_state': 'finished',
      }));

      expect(response.reply, '你好，我是绒宝。');
      expect(response.emotion, RongbaoEmotion.happy);
      expect(response.action, 'none');
      expect(response.voiceText, '你好。');
      expect(response.turnState, RongbaoTurnState.finished);
      expect(response.usedStructuredOutput, isTrue);
    });

    test('ignores unapproved actions and unknown emotions', () {
      final response = RongbaoAIResponse.parse(jsonEncode({
        'reply': '收到。',
        'emotion': 'model_invented_emotion',
        'action': 'open_private_settings',
        'voice_text': '',
        'turn_state': 'unexpected',
      }));

      expect(response.emotion, RongbaoEmotion.neutral);
      expect(response.action, 'none');
      expect(response.voiceText, '收到。');
      expect(response.turnState, RongbaoTurnState.finished);
    });

    test('accepts a JSON fenced response', () {
      final response = RongbaoAIResponse.parse('''
```json
{"reply":"测试成功","emotion":"curious","action":"none","voice_text":"测试成功","turn_state":"finished"}
```
''');

      expect(response.reply, '测试成功');
      expect(response.emotion, RongbaoEmotion.curious);
      expect(response.usedStructuredOutput, isTrue);
    });

    test('falls back to safe plain text when model ignores the contract', () {
      final response = RongbaoAIResponse.parse('这是一条普通文本回复。');

      expect(response.reply, '这是一条普通文本回复。');
      expect(response.emotion, RongbaoEmotion.neutral);
      expect(response.action, 'none');
      expect(response.usedStructuredOutput, isFalse);
    });

    test('rejects structured output without a non-empty reply', () {
      expect(
        () => RongbaoAIResponse.parse('{"emotion":"happy","action":"none"}'),
        throwsFormatException,
      );
    });


    test('rejects replies that exceed the app length limit', () {
      final oversized = List<String>.filled(
        RongbaoAIResponse.maxTextLength + 1,
        'a',
      ).join();
      expect(
        () => RongbaoAIResponse.parse(jsonEncode({'reply': oversized})),
        throwsFormatException,
      );
    });

    test('uses reply as the voice text when voice_text is missing', () {
      final response = RongbaoAIResponse.parse(
        jsonEncode({'reply': '默认朗读内容'}),
      );
      expect(response.voiceText, '默认朗读内容');
    });

    test('rejects empty output', () {
      expect(
        () => RongbaoAIResponse.parse('  '),
        throwsFormatException,
      );
    });
  });
}
