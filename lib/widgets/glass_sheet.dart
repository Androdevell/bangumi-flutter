import 'package:flutter/material.dart';

import '../app/app_motion.dart';
import '../app/visual_style.dart';
import 'ios_navigation_glass.dart';

Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) {
  final glass = AppVisualStyle.glass(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: !glass,
    useSafeArea: glass,
    backgroundColor: glass ? Colors.transparent : null,
    elevation: glass ? 0 : null,
    sheetAnimationStyle:
        AppMotionPolicy.reduce(context) ? AnimationStyle.noAnimation : null,
    builder: (context) {
      if (!glass) return builder(context);
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: IosGlassSurface(
            radius: 28,
            tintOpacity: .40,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.outline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Flexible(
                    child: MediaQuery.removeViewInsets(
                      context: context,
                      removeBottom: true,
                      child: Builder(builder: builder),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
