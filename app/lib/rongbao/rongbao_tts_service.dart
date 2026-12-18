import 'package:flutter_tts/flutter_tts.dart';

import 'rongbao_voice_settings.dart';

/// Device-native speech output. No audio is sent to Rongyin servers.
class RongbaoTtsService {
  RongbaoTtsService({FlutterTts? engine}) : _engine = engine ?? FlutterTts();

  final FlutterTts _engine;
  bool _disposed = false;

  Future<void> speak({
    required String text,
    required RongbaoVoiceProfile profile,
    required double rate,
  }) async {
    final normalizedText = text.trim();
    if (_disposed || normalizedText.isEmpty) return;

    await _engine.awaitSpeakCompletion(true);
    await _engine.setLanguage('zh-CN');
    await _engine.setSpeechRate(rate.clamp(0.75, 1.25).toDouble());
    await _engine.setPitch(profile.pitch);
    await _engine.setVolume(1.0);
    await _engine.speak(normalizedText);
  }

  Future<void> stop() async {
    if (_disposed) return;
    await _engine.stop();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    await _engine.stop();
    _disposed = true;
  }
}
