import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/rongbao/rongbao_conversation_controller.dart';

void main() {
  group('RongbaoConversationController', () {
    late RongbaoConversationController controller;

    setUp(() {
      controller = RongbaoConversationController();
    });

    tearDown(() {
      controller.dispose();
    });

    test('moves through thinking, speaking and waiting states', () {
      final token = controller.beginThinking();
      expect(controller.phase, RongbaoConversationPhase.thinking);
      expect(controller.isCurrentGeneration(token), isTrue);

      expect(controller.markSpeaking(token), isTrue);
      expect(controller.phase, RongbaoConversationPhase.speaking);

      expect(controller.finishTurn(token), isTrue);
      expect(controller.phase, RongbaoConversationPhase.waitingForUser);
    });

    test('interrupt invalidates an in-flight result', () {
      final token = controller.beginThinking();

      controller.interrupt();

      expect(controller.phase, RongbaoConversationPhase.interrupted);
      expect(controller.isCurrentGeneration(token), isFalse);
      expect(controller.finishTurn(token), isFalse);
    });

    test('a newer turn makes an older result stale', () {
      final oldToken = controller.beginThinking();
      final newToken = controller.beginThinking();

      expect(controller.isCurrentGeneration(oldToken), isFalse);
      expect(controller.isCurrentGeneration(newToken), isTrue);
      expect(controller.finishTurn(oldToken), isFalse);
      expect(controller.phase, RongbaoConversationPhase.thinking);
    });

    test('records errors only for the current turn', () {
      final token = controller.beginThinking();

      expect(controller.failTurn(token, StateError('network')), isTrue);
      expect(controller.phase, RongbaoConversationPhase.error);
      expect(controller.errorMessage, contains('network'));
    });

    test('does not interrupt an idle or completed conversation', () {
      controller.interrupt();
      expect(controller.phase, RongbaoConversationPhase.idle);

      final token = controller.beginThinking();
      controller.finishTurn(token);
      controller.interrupt();
      expect(controller.phase, RongbaoConversationPhase.waitingForUser);
    });
  });

  group('RongbaoSpeechSegmenter', () {
    test('splits on sentence punctuation and preserves punctuation', () {
      const segmenter = RongbaoSpeechSegmenter();
      expect(
        segmenter.split('你好。今天怎么样？我很好！'),
        ['你好。', '今天怎么样？', '我很好！'],
      );
    });

    test('splits long text by Unicode code points without breaking emoji', () {
      const segmenter = RongbaoSpeechSegmenter(maxRunes: 3);
      final segments = segmenter.split('甲乙😀丙丁');
      expect(segments, ['甲乙😀', '丙丁']);
      expect(segments.join(), '甲乙😀丙丁');
    });

    test('returns no segments for blank text', () {
      expect(const RongbaoSpeechSegmenter().split('  '), isEmpty);
    });
  });
}
