import 'package:flutter/material.dart';
import '../core/settings/theme_preferences.dart';

@immutable
class AppVisualStyle extends ThemeExtension<AppVisualStyle> {
  const AppVisualStyle(this.style, {this.pureWhite = false});
  final InterfaceStyle style;
  final bool pureWhite;
  static bool glass(BuildContext context) =>
      Theme.of(context).extension<AppVisualStyle>()?.style ==
      InterfaceStyle.liquidGlass;

  static bool usesPureWhite(BuildContext context) =>
      Theme.of(context).extension<AppVisualStyle>()?.pureWhite ?? false;

  @override
  AppVisualStyle copyWith({InterfaceStyle? style, bool? pureWhite}) =>
      AppVisualStyle(
        style ?? this.style,
        pureWhite: pureWhite ?? this.pureWhite,
      );
  @override
  AppVisualStyle lerp(covariant AppVisualStyle? other, double t) =>
      other == null || t < .5 ? this : other;
}
