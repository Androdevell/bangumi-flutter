import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/visual_style.dart';
import 'ios_navigation_glass.dart';
import 'settings_surface.dart';

/// 二级页面共用的返回和操作控件。标题位于阅读层，操作浮在其上方。
class GlassPageBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassPageBar({
    super.key,
    this.title,
    this.actions = const [],
    this.raised = false,
    this.glassActions = true,
  });

  final Widget? title;
  final List<Widget> actions;
  final bool raised;
  final bool glassActions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  static EdgeInsets scrollPadding(BuildContext context, EdgeInsets padding) =>
      AppVisualStyle.glass(context)
          ? padding.copyWith(
            top:
                padding.top +
                MediaQuery.viewPaddingOf(context).top +
                kToolbarHeight,
          )
          : padding;

  @override
  Widget build(BuildContext context) {
    final glass = AppVisualStyle.glass(context);
    if (!glass && !raised) {
      return AppBar(title: title, actions: actions);
    }
    final surface = Theme.of(context).colorScheme.surface;
    final route = ModalRoute.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    Widget controls(Widget child) {
      final material =
          glass
              ? IosGlassSurface(radius: 24, child: child)
              : Material(
                shape: const StadiumBorder(),
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                child: child,
              );
      return SettingsShadow(radius: 24, enabled: raised, child: material);
    }

    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: raised ? 72 : null,
      leading:
          (route?.impliesAppBarDismissal ?? false)
              ? Center(
                child: controls(
                  route is PageRoute && route.fullscreenDialog
                      ? const CloseButton()
                      : const BackButton(),
                ),
              )
              : null,
      title: title,
      centerTitle: true,
      systemOverlayStyle:
          Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
      backgroundColor: glass ? Colors.transparent : surface,
      surfaceTintColor: Colors.transparent,
      flexibleSpace:
          !glass
              ? null
              : IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        surface,
                        surface.withValues(alpha: contrast ? 1 : .92),
                        surface.withValues(alpha: contrast ? 1 : .72),
                      ],
                      stops: const [0, .55, 1],
                    ),
                  ),
                ),
              ),
      actions: [
        if (actions.isNotEmpty)
          Padding(
            padding: EdgeInsetsDirectional.only(end: raised ? 14 : 8),
            child: Center(
              child:
                  glassActions
                      ? controls(
                        Row(mainAxisSize: MainAxisSize.min, children: actions),
                      )
                      : Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
          ),
      ],
    );
  }
}

/// 筛选项共享一个材质层，横向滚动时保持固定边界。
class GlassFilterStrip extends StatelessWidget {
  const GlassFilterStrip({super.key, required this.child, this.glass = true});
  final Widget child;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: child,
    );
    return glass && AppVisualStyle.glass(context)
        ? IosGlassSurface(
          radius: 24,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: scroll,
          ),
        )
        : scroll;
  }
}
