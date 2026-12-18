import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/holiday_interaction/holiday_phrase_interaction.dart';

void main() {
  group('Holiday phrase registry', () {
    test('contains the initial holiday phrases', () {
      expect(HolidayPhraseInteraction.registeredPhrases, contains('国庆快乐'));
      expect(HolidayPhraseInteraction.phrases.keys, contains('新年快乐'));
      expect(HolidayPhraseInteraction.phrases.keys, contains('春节快乐'));
      expect(HolidayPhraseInteraction.phrases.keys, contains('中秋快乐'));
      expect(HolidayPhraseInteraction.phrases.keys, contains('圣诞快乐'));
      expect(HolidayPhraseInteraction.phrases.keys, contains('元旦快乐'));
    });

    test('uses exact phrases only', () {
      expect(HolidayPhraseInteraction.hasExactPhrase('国庆快乐'), isTrue);
      expect(HolidayPhraseInteraction.phrases.containsKey('大家国庆快乐'), isFalse);
      expect(HolidayPhraseInteraction.phrases.containsKey('国庆快乐呀'), isFalse);
      expect(HolidayPhraseInteraction.phrases.containsKey('  国庆快乐'), isFalse);
    });
  });
}
