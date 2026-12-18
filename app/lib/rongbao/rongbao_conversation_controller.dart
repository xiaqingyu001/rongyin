import 'package:flutter/foundation.dart';

/// The conversation lifecycle is separate from widgets and model providers.
enum RongbaoConversationPhase {
  idle,
  thinking,
  speaking,
  waitingForUser,
  interrupted,
  error,
}

class RongbaoConversationController extends ChangeNotifier {
  RongbaoConversationPhase _phase = RongbaoConversationPhase.idle;
  int _generation = 0;
  String? _errorMessage;
  bool _disposed = false;

  RongbaoConversationPhase get phase => _phase;
  int get generation => _generation;
  String? get errorMessage => _errorMessage;
  bool get isThinking => _phase == RongbaoConversationPhase.thinking;
  bool get isSpeaking => _phase == RongbaoConversationPhase.speaking;
  bool get canInterrupt => isThinking || isSpeaking;

  /// Starts a new local turn and returns its generation token.
  ///
  /// Any older asynchronous result becomes stale and must not update the UI.
  int beginThinking() {
    _generation++;
    _errorMessage = null;
    _setPhase(RongbaoConversationPhase.thinking);
    return _generation;
  }

  bool isCurrentGeneration(int token) => token == _generation;

  bool markSpeaking(int token) {
    if (!isCurrentGeneration(token)) return false;
    _setPhase(RongbaoConversationPhase.speaking);
    return true;
  }

  bool finishTurn(int token) {
    if (!isCurrentGeneration(token)) return false;
    _errorMessage = null;
    _setPhase(RongbaoConversationPhase.waitingForUser);
    return true;
  }

  bool failTurn(int token, Object error) {
    if (!isCurrentGeneration(token)) return false;
    _errorMessage = error.toString();
    _setPhase(RongbaoConversationPhase.error);
    return true;
  }

  /// Invalidates the current result locally. It does not guarantee that an
  /// already-sent HTTP request is cancelled by the remote provider.
  void interrupt() {
    if (!canInterrupt) return;
    _generation++;
    _errorMessage = null;
    _setPhase(RongbaoConversationPhase.interrupted);
  }

  void reset() {
    _errorMessage = null;
    _setPhase(RongbaoConversationPhase.idle);
  }

  void _setPhase(RongbaoConversationPhase next) {
    if (_phase == next) return;
    _phase = next;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Splits a complete response into natural speech chunks.
///
/// This is local TTS chunking, not model streaming: the provider still returns
/// the complete response before these segments can be spoken.
class RongbaoSpeechSegmenter {
  const RongbaoSpeechSegmenter({this.maxRunes = 90});

  final int maxRunes;

  static const Set<int> _sentenceEndings = {
    0x3002, // 。
    0xFF01, // ！
    0xFF1F, // ？
    0x0021, // !
    0x003F, // ?
    0x003B, // ;
    0xFF1B, // ；
    0x000A, // newline
  };

  List<String> split(String text) {
    final runes = text.trim().runes.toList(growable: false);
    if (runes.isEmpty) return const [];
    final limit = maxRunes < 1 ? 1 : maxRunes;
    final segments = <String>[];
    final buffer = <int>[];

    void flush() {
      final value = String.fromCharCodes(buffer).trim();
      if (value.isNotEmpty) segments.add(value);
      buffer.clear();
    }

    for (final rune in runes) {
      buffer.add(rune);
      if (_sentenceEndings.contains(rune) || buffer.length >= limit) {
        flush();
      }
    }
    flush();
    return List.unmodifiable(segments);
  }
}
