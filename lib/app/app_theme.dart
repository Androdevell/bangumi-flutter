import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'app_motion.dart';
import 'visual_style.dart';
import '../core/settings/theme_preferences.dart';
import '../widgets/liquid_glass.dart';

abstract final class AppTheme {
  static const _brand = Color(0xFFE85D87);

  static ThemeData light({
    Color? seed,
    ColorScheme? dynamicScheme,
    InterfaceStyle style = InterfaceStyle.material,
    bool pureWhite = false,
  }) {
    final ColorScheme scheme;
    if (dynamicScheme != null) {
      scheme = dynamicScheme;
    } else if (seed != null) {
      scheme = ColorScheme.fromSeed(seedColor: seed);
    } else {
      final glass = style == InterfaceStyle.liquidGlass;
      scheme = ColorScheme.fromSeed(
        seedColor: _brand,
        primary: glass ? const Color(0xFFA83058) : _brand,
        surface: glass ? const Color(0xFFFCFAF9) : const Color(0xFFFFF9FB),
        surfaceContainerLowest: Colors.white,
      );
    }
    return _build(
      pureWhite
          ? scheme.copyWith(
            surface: Colors.white,
            surfaceBright: Colors.white,
            surfaceDim: const Color(0xFFF8F8FA),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFDFDFD),
            surfaceContainer: const Color(0xFFFCFCFD),
            surfaceContainerHigh: const Color(0xFFFAFAFB),
            surfaceContainerHighest: const Color(0xFFF6F6F8),
            onSurface: const Color(0xFF17171A),
            onSurfaceVariant: const Color(0xFF55555B),
            outline: const Color(0xFF77777D),
            outlineVariant: const Color(0xFFDDDEE2),
          )
          : scheme,
      style,
      pureWhite: pureWhite,
    );
  }

  static ThemeData dark({
    Color? seed,
    ColorScheme? dynamicScheme,
    InterfaceStyle style = InterfaceStyle.material,
  }) {
    if (dynamicScheme != null) return _build(dynamicScheme, style);
    if (seed != null) {
      return _build(
        ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        style,
      );
    }
    final scheme = ColorScheme.fromSeed(
      seedColor: _brand,
      brightness: Brightness.dark,
      primary: const Color(0xFFFF8DAA),
      surface: const Color(0xFF171417),
      surfaceContainerLowest: const Color(0xFF100E10),
    );
    return _build(scheme, style);
  }

  static ThemeData _build(
    ColorScheme scheme,
    InterfaceStyle style, {
    bool pureWhite = false,
  }) {
    final glass = style == InterfaceStyle.liquidGlass;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          glass && !pureWhite ? Colors.transparent : scheme.surface,
      extensions: [AppVisualStyle(style, pureWhite: pureWhite)],
      fontFamilyFallback: const [
        'PingFang SC',
        'Hiragino Sans GB',
        'Microsoft YaHei UI',
        'Microsoft YaHei',
        'Noto Sans CJK SC',
      ],
      textTheme: Typography.material2021().black
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
          .copyWith(
            headlineMedium: TextStyle(
              color: scheme.onSurface,
              fontSize: glass ? 34 : 28,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
            titleLarge: TextStyle(
              color: scheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
            titleMedium: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
            bodyMedium: TextStyle(
              color: glass ? scheme.onSurface : scheme.onSurfaceVariant,
              fontSize: glass ? 16 : 14,
              height: 1.45,
              letterSpacing: 0,
            ),
          ),
      cardTheme: CardThemeData(
        elevation: pureWhite ? 3 : (glass || ios ? 0 : 1),
        shadowColor: scheme.shadow.withValues(
          alpha: pureWhite ? .14 : (ios ? 0 : .16),
        ),
        surfaceTintColor:
            pureWhite
                ? Colors.transparent
                : scheme.primary.withValues(alpha: ios ? 0 : .035),
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(glass ? 20 : 16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: pureWhite ? .34 : (ios ? .32 : .55),
            ),
          ),
        ),
      ),
      tabBarTheme:
          glass
              ? TabBarThemeData(
                indicatorColor: scheme.primary,
                labelColor: scheme.primary,
                unselectedLabelColor: scheme.onSurfaceVariant,
                labelStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                dividerColor: scheme.outlineVariant.withValues(alpha: .5),
              )
              : null,
      chipTheme:
          glass
              ? ChipThemeData(
                shape: const StadiumBorder(),
                side: BorderSide.none,
                backgroundColor: scheme.surfaceContainerLow,
                selectedColor: scheme.primaryContainer,
                showCheckmark: true,
              )
              : null,
      segmentedButtonTheme:
          glass
              ? SegmentedButtonThemeData(
                style: SegmentedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  selectedBackgroundColor: scheme.primaryContainer,
                  selectedForegroundColor: scheme.onPrimaryContainer,
                  side: BorderSide.none,
                  minimumSize: const Size(44, 44),
                ),
              )
              : null,
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        elevation: glass ? 0 : 2,
        backgroundColor:
            glass ? Colors.transparent : scheme.surfaceContainerLowest,
        indicatorColor:
            glass
                ? scheme.primaryContainer.withValues(alpha: .68)
                : scheme.primaryContainer,
        surfaceTintColor: glass ? Colors.transparent : null,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 12,
            color: scheme.onSurfaceVariant,
            letterSpacing: 0,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor:
            glass ? Colors.transparent : scheme.surfaceContainerLowest,
        indicatorColor:
            glass
                ? scheme.primaryContainer.withValues(alpha: .68)
                : scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            glass ? scheme.surfaceContainerLowest : scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(glass ? 16 : 14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(glass ? 16 : 14),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      dividerColor: scheme.outlineVariant.withValues(alpha: 0.55),
      // InkSparkle 是 Android 12 的火花水波，iOS 上换成常规水波。
      splashFactory:
          glass || ios ? InkRipple.splashFactory : InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: glass || pureWhite ? 0 : 1,
        centerTitle: false,
        backgroundColor:
            pureWhite
                ? scheme.surface
                : scheme.surface.withValues(alpha: glass ? .9 : .94),
        surfaceTintColor:
            glass || pureWhite
                ? Colors.transparent
                : scheme.primary.withValues(alpha: .06),
      ),
      dialogTheme: DialogThemeData(
        elevation: 8,
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 8,
        backgroundColor: scheme.surfaceContainerLow,
        modalBackgroundColor: scheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(glass ? 22 : 14),
          ),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _MotionPageTransition(),
          TargetPlatform.windows: _MotionPageTransition(),
          TargetPlatform.linux: _MotionPageTransition(),
          TargetPlatform.macOS: _MotionPageTransition(),
          TargetPlatform.iOS: _MotionPageTransition(),
        },
      ),
    );
  }
}

class _MotionPageTransition extends PageTransitionsBuilder {
  const _MotionPageTransition();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final surface = AppGlassBackground(child: child);
    if (AppMotionPolicy.reduce(context)) return surface;
    final platform = Theme.of(context).platform;
    final PageTransitionsBuilder transition =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
            ? const CupertinoPageTransitionsBuilder()
            : const FadeUpwardsPageTransitionsBuilder();
    return transition.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      surface,
    );
  }
}
