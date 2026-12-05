import 'package:flutter/material.dart';

/// 为页首辅助操作提供低对比度底色及统一的触摸区域。
class QuietHeaderActions extends StatelessWidget {
  const QuietHeaderActions({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final highContrast = MediaQuery.highContrastOf(context);
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colors.onSurfaceVariant,
          backgroundColor: Color.alphaBlend(
            colors.onSurface.withValues(alpha: .045),
            colors.surface,
          ),
          disabledBackgroundColor: Colors.transparent,
          shape: const CircleBorder(),
          side: highContrast ? BorderSide(color: colors.outline) : null,
          minimumSize: const Size.square(44),
          iconSize: 21,
          padding: EdgeInsets.zero,
        ),
      ),
      child: child,
    );
  }
}
