import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Holiday phrases are consumed only from an explicit chat-submit handler.
/// Do not call this from builders, message renderers, search fields or comments.
class HolidayPhraseInteraction {
  HolidayPhraseInteraction._();

  static const Map<String, _HolidayPhrase> _phrases = {
    '国庆快乐': _HolidayPhrase(
      title: '国庆快乐',
      greeting: '祝大家国庆节快乐！',
      subtitle: '愿山河锦绣，岁月安康',
      symbol: '🇨🇳',
      celebration: '🎆',
    ),
    '新年快乐': _HolidayPhrase(
      title: '新年快乐',
      greeting: '新年快乐！',
      subtitle: '愿新的一年，喜乐常伴',
      symbol: '🎊',
      celebration: '🎇',
    ),
    '春节快乐': _HolidayPhrase(
      title: '春节快乐',
      greeting: '祝大家春节快乐！',
      subtitle: '愿团圆常在，万事顺遂',
      symbol: '🧧',
      celebration: '🏮',
    ),
    '中秋快乐': _HolidayPhrase(
      title: '中秋快乐',
      greeting: '祝大家中秋节快乐！',
      subtitle: '愿月圆人安，所念皆如愿',
      symbol: '🌕',
      celebration: '🏮',
    ),
    '圣诞快乐': _HolidayPhrase(
      title: '圣诞快乐',
      greeting: '祝大家圣诞节快乐！',
      subtitle: '愿温暖与快乐如约而至',
      symbol: '🎄',
      celebration: '❄️',
    ),
    '元旦快乐': _HolidayPhrase(
      title: '元旦快乐',
      greeting: '祝大家元旦快乐！',
      subtitle: '新的一年，继续一起向前',
      symbol: '✨',
      celebration: '🎆',
    ),
  };

  /// Returns true only when an exact phrase is consumed from a chat composer.
  /// The caller must return immediately when true, preventing normal sending.
  static bool tryConsumeChat(
    BuildContext context,
    String submittedText, {
    VoidCallback? clearInput,
  }) {
    final phrase = _phrases[submittedText];
    if (phrase == null) return false;

    clearInput?.call();
    unawaited(showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭节日祝福',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return _HolidayPhraseSequence(phrase: phrase);
      },
    ));
    return true;
  }
}

class _HolidayPhrase {
  const _HolidayPhrase({
    required this.title,
    required this.greeting,
    required this.subtitle,
    required this.symbol,
    required this.celebration,
  });

  final String title;
  final String greeting;
  final String subtitle;
  final String symbol;
  final String celebration;
}

class _HolidayPhraseSequence extends StatefulWidget {
  const _HolidayPhraseSequence({required this.phrase});

  final _HolidayPhrase phrase;

  @override
  State<_HolidayPhraseSequence> createState() => _HolidayPhraseSequenceState();
}

class _HolidayPhraseSequenceState extends State<_HolidayPhraseSequence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _stage = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _beginSequence());
  }

  Future<void> _beginSequence() async {
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 1250));
    if (!mounted) return;
    setState(() => _stage = 1);
    try {
      await _controller.forward();
    } on TickerCanceled {
      // The user closed the celebration while it was animating.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phrase = widget.phrase;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    if (_stage == 0) {
      return SafeArea(
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              decoration: BoxDecoration(
                color: const Color(0xFF18243A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF8EACDA)),
                boxShadow: const [
                  BoxShadow(color: Colors.black45, blurRadius: 30, spreadRadius: 3),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(phrase.symbol, style: const TextStyle(fontSize: 42)),
                  const SizedBox(height: 12),
                  Text(
                    phrase.greeting,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '来自绒音的节日祝福',
                    style: TextStyle(color: Color(0xFFCAD7EF), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: const Color(0xFF101B30),
      child: SafeArea(
        child: InkWell(
          onTap: () => Navigator.of(context).maybePop(),
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final progress = reduceMotion ? 1.0 : _controller.value;
                return Opacity(
                  opacity: reduceMotion ? 1 : progress.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: reduceMotion ? 1 : 0.88 + progress * 0.12,
                    child: child,
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      phrase.celebration,
                      style: const TextStyle(fontSize: 58),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      phrase.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      phrase.subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFD8E4FA),
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      '绒音 · 节日特别呈现',
                      style: TextStyle(
                        color: Color(0xFF9FB7DF),
                        fontSize: 12,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      '轻触屏幕返回聊天',
                      style: TextStyle(color: Color(0xFF9FB7DF), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
