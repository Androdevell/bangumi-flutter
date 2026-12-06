import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

import '../app/app_motion.dart';
import '../app/visual_style.dart';
import '../core/diagnostics/network_timing.dart';
import 'liquid_glass.dart';

/// UIKit 渲染实时背景，Flutter 保留前景的交互和无障碍语义。
class IosGlassSurface extends StatelessWidget {
  const IosGlassSurface({
    super.key,
    required this.child,
    this.radius = 32,
    this.tintOpacity = .14,
    this.lightTintOpacity,
    this.subdued = false,
  });

  final Widget child;
  final double radius;
  final double tintOpacity;
  /// 为亮色原生玻璃指定白色覆盖的不透明度。
  ///
  /// UIKit 仍然渲染动态材质。
  final double? lightTintOpacity;
  final bool subdued;

  static bool enabled(BuildContext context) =>
      isIos(context) && Platform.isIOS && !MediaQuery.highContrastOf(context);

  static bool isIos(BuildContext context) =>
      Theme.of(context).platform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) {
    if (!enabled(context)) {
      return LiquidGlassSurface(
        blur: true,
        radius: radius,
        subdued: subdued,
        child: child,
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final white = AppVisualStyle.usesPureWhite(context);
    final tint =
        !dark && lightTintOpacity != null
            ? Colors.white.withValues(alpha: lightTintOpacity!)
            : white
            ? Colors.white.withValues(alpha: .32)
            : (subdued
                    ? const Color(0xFF40383E)
                    : dark
                    ? Colors.black
                    : Colors.white)
                .withValues(alpha: subdued && !dark ? .09 : tintOpacity);
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: UiKitView(
              key: ValueKey((dark, radius, subdued)),
              viewType: 'com.bgm.irena/navigation-glass',
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
              creationParams: {
                'dark': dark,
                'subdued': subdued,
                'radius': radius,
                'diagnostics': NetworkTiming.enabled,
              },
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                color: tint,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 悬浮栏覆盖滚动视口，页面按 [inset] 预留底部空间，让最后一项仍能滚到玻璃上方。
class IosFloatingTabBody extends InheritedWidget {
  const IosFloatingTabBody({
    super.key,
    required this.inset,
    required super.child,
  });

  /// 悬浮栏总占用：栏高 + 外边距 + 安全区。
  final double inset;

  static double bottomInsetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IosFloatingTabBody>()?.inset ??
      0;

  @override
  bool updateShouldNotify(IosFloatingTabBody oldWidget) =>
      oldWidget.inset != inset;
}

/// 保持命中范围不变，只让按钮内容在按下时缩小并轻弹复位。
class IosGlassTapTarget extends StatefulWidget {
  const IosGlassTapTarget({
    super.key,
    required this.child,
    required this.onTap,
    required this.borderRadius,
    this.color = Colors.transparent,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Color color;

  @override
  State<IosGlassTapTarget> createState() => _IosGlassTapTargetState();
}

class _IosGlassTapTargetState extends State<IosGlassTapTarget> {
  bool _pressed = false;

  @override
  void didUpdateWidget(IosGlassTapTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotionPolicy.reduce(context);
    return Material(
      color: widget.color,
      borderRadius: widget.borderRadius,
      child: InkWell(
        borderRadius: widget.borderRadius,
        onTap: widget.onTap,
        onHighlightChanged: (value) {
          if (widget.onTap != null && _pressed != value) {
            setState(() => _pressed = value);
          }
        },
        child: AnimatedScale(
          scale: _pressed && !reduce ? .96 : 1,
          duration:
              reduce
                  ? Duration.zero
                  : Duration(milliseconds: _pressed ? 95 : 230),
          curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}
