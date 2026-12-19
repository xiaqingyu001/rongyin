import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_voice_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Rongbao voice profiles', () {
    test('provides male and female voice choices', () {
      expect(
        RongbaoVoiceProfile.all.where((voice) => voice.gender == RongbaoVoiceGender.male).length,
        4,
      );
      expect(
        RongbaoVoiceProfile.all.where((voice) => voice.gender == RongbaoVoiceGender.female).length,
        4,
      );
    });

    test('falls back to the default voice for an unknown id', () {
      expect(RongbaoVoiceProfile.byId('not-found').id, 'male_young');
    });
  });

  group('Rongbao voice settings', () {
    late RongbaoVoiceSettings settings;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      settings = RongbaoVoiceSettings();
    });

    test('loads sensible defaults', () async {
      expect(await settings.loadVoiceId(), 'male_young');
      expect(await settings.loadRate(), 1.0);
      expect(await settings.loadAutoSpeak(), isFalse);
    });

    test('persists voice preferences', () async {
      await settings.saveVoiceId('female_mature');
      await settings.saveRate(1.15);
      await settings.saveAutoSpeak(true);

      expect(await settings.loadVoiceId(), 'female_mature');
      expect(await settings.loadRate(), 1.15);
      expect(await settings.loadAutoSpeak(), isTrue);
    });
    test('normalizes invalid legacy voice preferences on load', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('rongbao.voice.profile', 'unknown_voice');
      await prefs.setDouble('rongbao.voice.rate', 9.0);

      expect(await settings.loadVoiceId(), 'male_young');
      expect(await settings.loadRate(), 1.25);
    });

    test('rejects unknown profiles and normalizes non-finite rates', () async {
      await expectLater(
        settings.saveVoiceId('not_a_profile'),
        throwsArgumentError,
      );
      await settings.saveRate(double.nan);
      expect(await settings.loadRate(), 1.0);
    });
  });
}
