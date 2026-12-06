import 'dart:ui';

import 'package:material_ui/material_ui.dart';

Future<T?> showRongYinDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool maskEnabled = true,
  double maskOpacity = 0.48,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: '关闭弹窗',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          if (maskEnabled)
            Positioned.fill(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: maskOpacity.clamp(0.15, 0.85).toDouble()),
                  ),
                ),
              ),
            ),
          Center(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: builder(dialogContext),
              ),
            ),
          ),
        ],
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curve),
          child: child,
        ),
      );
    },
  );
}
