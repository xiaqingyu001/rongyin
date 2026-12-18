import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../visual/rongyin_mark.dart';

/// Local-only trigger and presentation for official RongYin easter eggs.
class OfficialEasterEgg {
  OfficialEasterEgg._();

  static const String firstLaunchCode = '20270117';
  static bool _dialogOpen = false;

  static bool matches(String submittedText) => submittedText == firstLaunchCode;

  /// Checks a group of app-owned text controllers before a normal submit.
  static bool tryConsumeAny(
    BuildContext context,
    Iterable<TextEditingController> controllers,
  ) {
    for (final controller in controllers) {
      if (matches(controller.text)) {
        return tryConsume(
          context,
          controller.text,
          clearInput: controller.clear,
        );
      }
    }
    return false;
  }

  /// Exact-match only. Returns true when the text is consumed as an easter egg.
  ///
  /// [clearInput] is called before showing the overlay so the trigger code can
  /// never continue into a normal message, comment, or submission.
  static bool tryConsume(
    BuildContext context,
    String submittedText, {
    VoidCallback? clearInput,
  }) {
    if (!matches(submittedText)) return false;

    clearInput?.call();
    if (_dialogOpen) return true;

    _dialogOpen = true;
    unawaited(
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: '关闭绒音首发纪念彩蛋',
        barrierColor: Colors.black.withValues(alpha: 0.88),
        transitionDuration: Duration.zero,
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          return _FirstLaunchEasterEgg(
            onClose: () {
              if (Navigator.of(dialogContext).canPop()) {
                Navigator.of(dialogContext).pop();
              }
            },
          );
        },
      ).whenComplete(() => _dialogOpen = false),
    );
    return true;
  }
}

class _FirstLaunchEasterEgg extends StatefulWidget {
  const _FirstLaunchEasterEgg({required this.onClose});

  final VoidCallback onClose;

  @override
  State<_FirstLaunchEasterEgg> createState() => _FirstLaunchEasterEggState();
}

class _FirstLaunchEasterEggState extends State<_FirstLaunchEasterEgg>
    with SingleTickerProviderStateMixin {
  late final AnimationController _revealController;
  int _stage = 0;

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _playSequence());
  }

  Future<void> _playSequence() async {
    if (!mounted) return;
    try {
      if (_reduceMotion) {
        if (!mounted) return;
        setState(() => _stage = 2);
        return;
      }

      await _revealController.forward(from: 0);
      if (!mounted) return;
      setState(() => _stage = 1);

      await _revealController.forward(from: 0);
      if (!mounted) return;
      setState(() => _stage = 2);
    } on TickerCanceled {
      // The user closed the overlay while an animation was running.
    }
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF070A13),
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.25),
                      radius: 1.15,
                      colors: [
                        const Color(0xFF243D68).withValues(alpha: 0.52),
                        const Color(0xFF070A13),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: '关闭彩蛋',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _buildStage(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStage() {
    if (_stage == 0) {
      return AnimatedBuilder(
        key: const ValueKey('easter-egg-logo'),
        animation: _revealController,
        builder: (context, child) {
          final value = Curves.easeOutBack.transform(_revealController.value);
          return Opacity(
            opacity: _revealController.value.clamp(0.0, 1.0).toDouble(),
            child: Transform.scale(scale: 0.45 + value * 0.55, child: child),
          );
        },
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RongYinMark(size: 126),
            SizedBox(height: 22),
            Text(
              '绒音',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: 7,
              ),
            ),
          ],
        ),
      );
    }

    if (_stage == 1) {
      return AnimatedBuilder(
        key: const ValueKey('easter-egg-title'),
        animation: _revealController,
        builder: (context, child) {
          final scale = 0.16 + Curves.easeOutBack.transform(
            _revealController.value,
          ) * 1.02;
          return Opacity(
            opacity: _revealController.value.clamp(0.0, 1.0).toDouble(),
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: const Text(
          '绒音APP上线啦！！！',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFE5EDFF),
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            shadows: [
              Shadow(color: Color(0xFF789BDF), blurRadius: 28),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('easter-egg-blessing'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: Color(0xFFB9CCFF),
            size: 42,
          ),
          const SizedBox(height: 22),
          const Text(
            '愿每一段旋律，都能陪你走过一段时光。\n\n'
            '愿你在绒音听见喜欢的声音，遇见同频的人，'
            '分享自己的热爱，也自在地做自己。\n\n'
            '感谢每一位来到这里的你。\n'
            '因为有你，绒音才有了真正的意义。\n\n'
            '愿未来的每一次打开，都有值得期待的小小惊喜。',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFE8EDFA),
              fontSize: 16,
              height: 1.9,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 30),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB9CCFF),
              foregroundColor: const Color(0xFF10182A),
              padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 13),
            ),
            onPressed: widget.onClose,
            child: const Text('收下这份祝福'),
          ),
        ],
      ),
    );
  }
}
