import 'package:flutter_tts/flutter_tts.dart';

import 'rongbao_voice_settings.dart';

/// Small seam around the platform plugin so speech behavior can be tested
/// without invoking native platform channels.
abstract interface class RongbaoSpeechEngine {
  Future<void> configure({required double rate, required double pitch});
  Future<void> speak(String text);
  Future<void> stop();
}

class FlutterTtsRongbaoSpeechEngine implements RongbaoSpeechEngine {
  FlutterTtsRongbaoSpeechEngine({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> configure({required double rate, required double pitch}) async {
    await _tts.awaitSpeakCompletion(true);
    await _tts.setLanguage('zh-CN');
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    await _tts.setVolume(1.0);
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}

/// Device-native speech output. No audio is sent to Rongyin servers.
class RongbaoTtsService {
  RongbaoTtsService({RongbaoSpeechEngine? engine})
      : _engine = engine ?? FlutterTtsRongbaoSpeechEngine();

  final RongbaoSpeechEngine _engine;
  bool _disposed = false;
  int _playbackGeneration = 0;

  Future<void> speak({
    required String text,
    required RongbaoVoiceProfile profile,
    required double rate,
  }) {
    return speakSegments(
      segments: [text],
      profile: profile,
      rate: rate,
    );
  }

  /// Speaks already-generated text in order, configuring the native engine
  /// once for the complete response.
  Future<void> speakSegments({
    required Iterable<String> segments,
    required RongbaoVoiceProfile profile,
    required double rate,
  }) async {
    if (_disposed) return;
    final playbackGeneration = ++_playbackGeneration;
    final normalizedSegments = segments
        .map((segment) => segment.trim())
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    if (normalizedSegments.isEmpty) return;

    await _engine.configure(
      rate: rate.clamp(0.75, 1.25).toDouble(),
      pitch: profile.pitch,
    );
    if (_disposed || playbackGeneration != _playbackGeneration) return;
    for (final segment in normalizedSegments) {
      if (_disposed || playbackGeneration != _playbackGeneration) return;
      await _engine.speak(segment);
      if (_disposed || playbackGeneration != _playbackGeneration) return;
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    // Invalidate the playback loop before asking the native engine to stop.
    // This prevents a later sentence from starting after the current one ends.
    _playbackGeneration++;
    try {
      await _engine.stop();
    } catch (_) {
      // Stop is best-effort: a missing platform TTS engine must not break chat.
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playbackGeneration++;
    try {
      await _engine.stop();
    } catch (_) {
      // Disposal must remain safe when the platform speech service is absent.
    }
  }
}
