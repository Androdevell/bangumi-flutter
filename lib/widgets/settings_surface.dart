import 'package:flutter/material.dart';

import '../app/visual_style.dart';
import 'common.dart';

/// 设置页的投影在裁剪层外绘制，保留圆角内的触摸反馈。
class SettingsShadow extends StatelessWidget {
  const SettingsShadow({
    super.key,
    required this.child,
    this.radius = 22,
    this.enabled = true,
  });

  final Widget child;
  final double radius;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || MediaQuery.highContrastOf(context)) return child;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final white = AppVisualStyle.usesPureWhite(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(
              alpha:
                  dark
                      ? .28
                      : white
                      ? .045
                      : .075,
            ),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
          BoxShadow(
            color: colors.shadow.withValues(
              alpha:
                  dark
                      ? .19
                      : white
                      ? .028
                      : .045,
            ),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 单张底板容纳同一组设置，行间使用分隔线。
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(22);
    return SettingsShadow(
      child: Material(
        color: colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: colors.outlineVariant.withValues(
              alpha: MediaQuery.highContrastOf(context) ? 1 : .32,
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SettingsFooter extends StatelessWidget {
  const SettingsFooter({
    super.key,
    required this.child,
    this.note,
    this.maxWidth = 780,
    this.enabled = true,
  });

  final Widget child;
  final Widget? note;
  final double maxWidth;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ContentFrame(
      maxWidth: maxWidth,
      shrinkWrap: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 13),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note != null) ...[note!, const SizedBox(height: 8)],
            SettingsShadow(radius: 28, enabled: enabled, child: child),
          ],
        ),
      ),
    ),
  );
}
