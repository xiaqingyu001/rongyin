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
  });
}
