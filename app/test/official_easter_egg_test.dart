import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/easter_egg/official_easter_egg.dart';

void main() {
  group('OfficialEasterEgg trigger matching', () {
    test('accepts the exact official first-launch code', () {
      expect(OfficialEasterEgg.matches('20270117'), isTrue);
    });

    test('rejects partial, padded, or extended text', () {
      expect(OfficialEasterEgg.matches('2027011'), isFalse);
      expect(OfficialEasterEgg.matches(' 20270117'), isFalse);
      expect(OfficialEasterEgg.matches('20270117 '), isFalse);
      expect(OfficialEasterEgg.matches('20270117!'), isFalse);
      expect(OfficialEasterEgg.matches('hello 20270117'), isFalse);
    });
  });
}
