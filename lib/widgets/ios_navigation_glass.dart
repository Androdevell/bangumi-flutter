import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

import '../core/diagnostics/network_timing.dart';

/// 原生材质只占导航栏面积，图标、焦点和选中状态由 Flutter 管理。
class IosNavigationGlass extends StatelessWidget {
  const IosNavigationGlass({
    super.key,
    required this.child,
    required this.overLandscape,
  });

  final Widget child;
  final bool overLandscape;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: UiKitView(
              key: ValueKey((dark, overLandscape)),
              viewType: 'com.bgm.irena/navigation-glass',
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
              creationParams: {
                'dark': dark,
                'overLandscape': overLandscape,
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
