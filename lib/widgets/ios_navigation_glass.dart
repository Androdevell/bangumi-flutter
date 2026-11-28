import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

import '../core/diagnostics/network_timing.dart';

/// 原生材质只占导航栏面积，图标、焦点和选中状态由 Flutter 管理。
class IosNavigationGlass extends StatelessWidget {
  const IosNavigationGlass({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: UiKitView(
              key: ValueKey(dark),
              viewType: 'com.bgm.irena/navigation-glass',
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
              creationParams: {
                'dark': dark,
                'diagnostics': NetworkTiming.enabled,
              },
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 底栏覆盖滚动视口，末尾留出同等空间，让最后一项仍可滚到玻璃上方。
class IosFloatingTabBody extends InheritedWidget {
  const IosFloatingTabBody({super.key, required super.child});

  static double bottomInsetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IosFloatingTabBody>() == null
          ? 0
          : MediaQuery.paddingOf(context).bottom;

  @override
  bool updateShouldNotify(IosFloatingTabBody oldWidget) => false;
}
