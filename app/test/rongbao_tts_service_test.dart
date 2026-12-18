import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_tts_service.dart';
import 'package:rongyin_app/rongbao/rongbao_voice_settings.dart';

class FakeRongbaoSpeechEngine implements RongbaoSpeechEngine {
  double? configuredRate;
  double? configuredPitch;
  String? spokenText;
  final List<String> spokenTexts = [];
  int stopCount = 0;
  int configureCount = 0;
  Future<void>? speakGate;
  Completer<void>? speakStarted;

  @override
  Future<void> configure({required double rate, required double pitch}) async {
    configureCount++;
    configuredRate = rate;
    configuredPitch = pitch;
  }

  @override
  Future<void> speak(String text) async {
    spokenText = text;
    spokenTexts.add(text);
    if (speakStarted != null && !speakStarted!.isCompleted) {
      speakStarted!.complete();
    }
    await speakGate;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RongbaoTtsService', () {
    late FakeRongbaoSpeechEngine engine;
    late RongbaoTtsService service;

    setUp(() {
      engine = FakeRongbaoSpeechEngine();
      service = RongbaoTtsService(engine: engine);
    });

    test('uses the selected profile and trims speech text', () async {
      await service.speak(
        text: '  你好，绒宝。  ',
        profile: RongbaoVoiceProfile.byId('female_girl'),
        rate: 1.1,
      );

      expect(engine.spokenText, '你好，绒宝。');
      expect(engine.configuredRate, 1.1);
      expect(engine.configuredPitch, 1.07);
      expect(engine.configureCount, 1);
    });

    test('clamps speech rate to the supported preference range', () async {
      await service.speak(
        text: '测试',
        profile: RongbaoVoiceProfile.byId('male_young'),
        rate: 2.0,
      );

      expect(engine.configuredRate, 1.25);
    });

    test('speaks multiple segments in order with one configuration', () async {
      await service.speakSegments(
        segments: ['第一句。', '第二句！'],
        profile: RongbaoVoiceProfile.byId('male_young'),
        rate: 1.0,
      );

      expect(engine.spokenTexts, ['第一句。', '第二句！']);
      expect(engine.configureCount, 1);
    });

    test('stops queued segments after the current native speech completes', () async {
      final started = Completer<void>();
      final release = Completer<void>();
      engine.speakStarted = started;
      engine.speakGate = release.future;

      final playback = service.speakSegments(
        segments: ['正在朗读。', '不应继续朗读！'],
        profile: RongbaoVoiceProfile.byId('male_young'),
        rate: 1.0,
      );

      await started.future;
      await service.stop();
      release.complete();
      await playback;

      expect(engine.spokenTexts, ['正在朗读。']);
    });

    test('does not invoke the engine for empty text', () async {
      await service.speak(
        text: '  ',
        profile: RongbaoVoiceProfile.byId('male_young'),
        rate: 1.0,
      );

      expect(engine.configureCount, 0);
      expect(engine.spokenText, isNull);
    });

    test('stops speech and prevents use after disposal', () async {
      await service.stop();
      await service.dispose();
      await service.speak(
        text: '不应播放',
        profile: RongbaoVoiceProfile.byId('male_young'),
        rate: 1.0,
      );

      expect(engine.stopCount, 2);
      expect(engine.configureCount, 0);
    });
  });

  group('RongbaoVoiceSettings', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persists profile, rate and auto-speak preference', () async {
      final settings = RongbaoVoiceSettings();

      await settings.saveVoiceId('female_girl');
      await settings.saveRate(1.15);
      await settings.saveAutoSpeak(true);

      expect(await settings.loadVoiceId(), 'female_girl');
      expect(await settings.loadRate(), 1.15);
      expect(await settings.loadAutoSpeak(), isTrue);
    });

    test('clamps stored rate to the supported range', () async {
      final settings = RongbaoVoiceSettings();

      await settings.saveRate(9.0);

      expect(await settings.loadRate(), 1.25);
    });
  });
}
