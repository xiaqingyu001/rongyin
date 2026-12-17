import 'package:flutter_tts/flutter_tts.dart';

/// Device-local TTS adapter for Rongbao.
///
/// This adapter deliberately has no dependency on any AI model or API key.
/// A future cloud TTS provider can implement the same interface without
/// changing Rongbao's model/personality layer.
class RongbaoTtsService {
  RongbaoTtsService({FlutterTts? engine}) : _engine = engine ?? FlutterTts();

  final FlutterTts _engine;

  static double pitchForVoice(String voiceId) {
    switch (voiceId) {
      case 'male_shota':
        return 1.28;
      case 'male少年':
        return 1.16;
      case 'male_gentle':
        return 0.98;
      case 'female_loli':
        return 1.24;
      case 'female_girl':
        return 1.14;
      case 'female_mature':
        return 0.94;
      case 'female_gentle':
        return 1.02;
      case 'male_young':
      default:
        return 1.08;
    }
  }

  Future<void> speak({
    required String text,
    required String voiceId,
    required double rate,
  }) async {
    final content = text.trim();
    if (content.isEmpty) {
      throw ArgumentError.value(text, 'text', '朗读内容不能为空');
    }

    await _engine.awaitSpeakCompletion(true);
    await _engine.setLanguage('zh-CN');
    await _engine.setSpeechRate(rate.clamp(0.5, 1.5).toDouble());
    await _engine.setPitch(pitchForVoice(voiceId));
    await _engine.setVolume(1.0);

    final result = await _engine.speak(content);
    if (result == 0) {
      throw StateError('设备语音引擎没有接受朗读请求');
    }
  }

  Future<void> stop() => _engine.stop();
}
