import 'package:flutter/material.dart';

import '../app/app_motion.dart';
import '../app/visual_style.dart';
import 'ios_navigation_glass.dart';

enum GlassSheetStyle { standard, collectionEditor }

Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  GlassSheetStyle style = GlassSheetStyle.standard,
}) {
  final glass = AppVisualStyle.glass(context);
  final lightCollection =
      glass &&
      IosGlassSurface.isIos(context) &&
      Theme.of(context).brightness == Brightness.light &&
      style == GlassSheetStyle.collectionEditor;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: !glass,
    useSafeArea: glass,
    backgroundColor: glass ? Colors.transparent : null,
    elevation: glass ? 0 : null,
    barrierColor: lightCollection ? Colors.black.withValues(alpha: .12) : null,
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
            lightTintOpacity:
                lightCollection
                    ? (AppVisualStyle.usesPureWhite(context) ? .72 : .64)
                    : null,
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
