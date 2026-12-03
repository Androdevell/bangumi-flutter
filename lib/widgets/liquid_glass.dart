import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../app/app_motion.dart';
import '../app/visual_style.dart';

/// 每个路由自带不透明底色，透明 Scaffold 不会透出上一页的文字。
class AppGlassBackground extends StatelessWidget {
  const AppGlassBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: Theme.of(context).colorScheme.surface, child: child);
}

/// 只为固定导航启用模糊，列表、表单和正文仅绘制半透明渐变。
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.blur = false,
    this.subdued = false,
    this.radius = 28,
  });
  final Widget child;
  final bool blur;
  final bool subdued;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final white = AppVisualStyle.usesPureWhite(context);
    final contrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    final shape = BorderRadius.circular(radius);
    Widget surface = Material(
      color:
          contrast
              ? scheme.surfaceContainerLowest
              : white
              ? Colors.white.withValues(alpha: blur ? .80 : .94)
              : (subdued && !dark
                      ? Color.alphaBlend(
                        const Color(0x1540383E),
                        scheme.surface,
                      )
                      : scheme.surface)
                  .withValues(
                    alpha: blur ? (dark ? .72 : .62) : (dark ? .86 : .68),
                  ),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: shape,
          gradient:
              contrast || subdued || white
                  ? null
                  : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: dark ? .065 : .25),
                      scheme.primary.withValues(alpha: dark ? .025 : .018),
                      Colors.white.withValues(alpha: dark ? .015 : .10),
                    ],
                    stops: const [0, .55, 1],
                  ),
        ),
        child: child,
      ),
    );
    if (blur && !contrast && !AppMotionPolicy.reduce(context)) {
      surface = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: surface,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow:
            blur && !contrast
                ? [
                  BoxShadow(
                    color: scheme.shadow.withValues(
                      alpha:
                          dark
                              ? .12
                              : white
                              ? .025
                              : .045,
                    ),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
                : const [],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: shape,
            border: Border.all(
              color:
                  contrast
                      ? scheme.outline
                      : subdued || white
                      ? scheme.outlineVariant.withValues(alpha: .55)
                      : Color.lerp(
                        Colors.white,
                        scheme.primary,
                        dark ? .55 : .14,
                      )!.withValues(alpha: dark ? .24 : .64),
            ),
          ),
          child: surface,
        ),
      ),
    );
  }
}

class AdaptiveCard extends StatelessWidget {
  const AdaptiveCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Card(clipBehavior: Clip.antiAlias, child: child);
}

class AdaptiveActionSurface extends StatelessWidget {
  const AdaptiveActionSurface({
    super.key,
    required this.child,
    this.classicColor,
  });
  final Widget child;
  final Color? classicColor;
  @override
  Widget build(BuildContext context) =>
      AppVisualStyle.glass(context)
          ? LiquidGlassSurface(child: child)
          : Material(
            color:
                classicColor ??
                Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(24),
            child: child,
          );
}
