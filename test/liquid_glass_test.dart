import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:bangumi_flutter/widgets/artwork_header.dart';
import 'package:bangumi_flutter/widgets/glass_page_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bangumi_flutter/app/app_motion.dart';
import 'package:bangumi_flutter/app/app_theme.dart';
import 'package:bangumi_flutter/app/bangumi_app.dart';
import 'package:bangumi_flutter/app/theme_controller.dart';
import 'package:bangumi_flutter/core/auth/secure_vault.dart';
import 'package:bangumi_flutter/core/localization/app_localizations.dart';
import 'package:bangumi_flutter/core/models.dart';
import 'package:bangumi_flutter/core/settings/app_preferences.dart';
import 'package:bangumi_flutter/core/settings/theme_preferences.dart';
import 'package:bangumi_flutter/data/bangumi_repository.dart';
import 'package:bangumi_flutter/features/discover/discover_page.dart';
import 'package:bangumi_flutter/features/discover/spring_calendar.dart';
import 'package:bangumi_flutter/features/profile/theme_settings_page.dart';
import 'package:bangumi_flutter/widgets/common.dart';
import 'package:bangumi_flutter/widgets/liquid_glass.dart';
import 'package:bangumi_flutter/widgets/subject_card.dart';

class _Vault extends MemorySecureVault {
  bool fail = false;
  int writes = 0;
  @override
  Future<void> write(String key, String value) async {
    writes++;
    if (fail) throw StateError('fixture failure');
    await super.write(key, value);
  }
}

class _Calendar extends Fake implements BangumiRepository {
  int reads = 0;
  @override
  bool get isLoggedIn => false;
  @override
  Future<Map<String, List<Subject>>> fetchCalendar() async {
    reads++;
    final items = List.generate(
      35,
      (i) => Subject(id: i + 1, title: 'Work $i'),
    );
    return {
      for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
        day: items,
    };
  }
}

Widget host(
  Widget child, {
  bool dark = false,
  MediaQueryData? media,
  bool reduced = false,
}) => MaterialApp(
  theme:
      dark
          ? AppTheme.dark(style: InterfaceStyle.liquidGlass)
          : AppTheme.light(style: InterfaceStyle.liquidGlass),
  builder:
      (context, child) => AppMotionPolicy(
        reduced: reduced,
        child: MediaQuery(data: media ?? MediaQuery.of(context), child: child!),
      ),
  home: child,
);

void main() {
  test(
    'fresh iOS preferences use glass and retain an explicit material choice',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final prefs = AppPreferences(_Vault());
      expect((await prefs.load()).theme.style, InterfaceStyle.liquidGlass);
      await prefs.setTheme(
        const ComposeThemePreferences(style: InterfaceStyle.material),
      );
      expect((await prefs.load()).theme.style, InterfaceStyle.material);
    },
  );

  testWidgets(
    'detail header clears a notched toolbar at large text with reduced effects',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        host(
          const Scaffold(
            extendBodyBehindAppBar: true,
            appBar: GlassPageBar(
              title: Text('Detail'),
              actions: [Icon(Icons.refresh)],
            ),
            body: SafeArea(
              top: false,
              child: ArtworkHeader(imageUrl: '', child: Text('Title')),
            ),
          ),
          reduced: true,
          dark: true,
          media: const MediaQueryData(
            size: Size(390, 844),
            highContrast: true,
            viewPadding: EdgeInsets.only(top: 59),
            padding: EdgeInsets.only(top: 59),
            textScaler: TextScaler.linear(1.6),
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.text('Title')).dy,
        closeTo(tester.getBottomLeft(find.byType(AppBar)).dy, 1),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('old and unknown style values keep existing color and mode', () {
    const old = ComposeThemePreferences(
      source: ThemeColorSource.custom,
      seed: Color(0xff123456),
      mode: ThemeMode.dark,
    );
    final json = jsonDecode(old.encode()) as Map<String, dynamic>;
    for (final value in [null, 'future-style']) {
      json['style'] = value;
      final restored = ComposeThemePreferences.decode(jsonEncode(json));
      expect(restored.style, InterfaceStyle.material);
      expect(restored.seed, old.seed);
      expect(restored.mode, old.mode);
      expect(restored.pureWhite, isFalse);
      expect(restored.source, old.source);
    }
  });
  test('style, system color and dark mode persist together', () async {
    final preferences = AppPreferences(_Vault());
    final controller = ThemeController(
      preferences,
      const ComposeThemePreferences(),
    );
    addTearDown(controller.dispose);
    await controller.apply(
      controller.settings.copyWith(
        style: InterfaceStyle.liquidGlass,
        source: ThemeColorSource.system,
        mode: ThemeMode.dark,
      ),
    );
    final restored = (await preferences.load()).theme;
    expect(restored.style, InterfaceStyle.liquidGlass);
    expect(restored.mode, ThemeMode.dark);
    expect(restored.source, ThemeColorSource.system);
  });
  testWidgets(
    'pure white applies and persists with raised iOS cards',
    (tester) async {
      tester.view.physicalSize = const Size(360, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vault = _Vault();
      final preferences = AppPreferences(vault);
      final calendar = _Calendar();
      const initial = ComposeThemePreferences(
        source: ThemeColorSource.custom,
        seed: Color(0xff256d73),
        style: InterfaceStyle.liquidGlass,
      );
      await tester.pumpWidget(
        BangumiApp(
          repository: calendar,
          preferences: preferences,
          initialTheme: initial,
        ),
      );
      await tester.pumpAndSettle();
      final discover = find.byType(DiscoverPage);
      final context = tester.element(discover);
      final controller = AppThemeScope.maybeOf(context)!;
      final original = Theme.of(context);
      expect(original.colorScheme.surface, isNot(Colors.white));
      expect(original.cardTheme.elevation, 0);

      unawaited(
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ThemeSettingsPage(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final choice = find.byKey(const ValueKey('theme-mode-pure-white'));
      await tester.tap(choice);
      await tester.pumpAndSettle();
      final draftTheme = Theme.of(tester.element(choice));
      expect(draftTheme.scaffoldBackgroundColor, Colors.white);
      expect(
        draftTheme.colorScheme.surfaceContainerHighest,
        const Color(0xFFF6F6F8),
      );
      expect(controller.settings.pureWhite, isFalse);
      expect(vault.writes, 0);
      await tester.tap(find.byKey(const ValueKey('theme-apply')));
      await tester.pumpAndSettle();

      final restored = (await preferences.load()).theme;
      expect(restored.mode, ThemeMode.light);
      expect(restored.pureWhite, isTrue);
      expect(restored.seed, initial.seed);
      expect(restored.style, initial.style);
      final theme = Theme.of(tester.element(find.byType(ThemeSettingsPage)));
      expect(theme.scaffoldBackgroundColor, Colors.white);
      expect(theme.colorScheme.surface, Colors.white);
      expect(theme.cardTheme.color, Colors.white);
      expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
      expect(theme.cardTheme.elevation, greaterThan(0));
      expect(theme.cardTheme.shadowColor!.a, greaterThan(0));
      expect(theme.colorScheme.primary, original.colorScheme.primary);

      Navigator.of(tester.element(find.byType(ThemeSettingsPage))).pop();
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/branding/discover_spring.png',
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(SpringCalendarGrid),
          matching: find.byType(Card),
        ),
        findsWidgets,
      );
      expect(calendar.reads, 1);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('preview stays a draft; sticky Apply persists it', (
    tester,
  ) async {
    final vault = _Vault();
    final preferences = AppPreferences(vault);
    final controller = ThemeController(
      preferences,
      const ComposeThemePreferences(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(ThemeSettingsPage(controller: controller)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('theme-style-liquidGlass')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('theme-style-liquidGlass')));
    await tester.pumpAndSettle();
    expect(vault.writes, 0);
    expect(controller.settings.style, InterfaceStyle.material);
    await tester.tap(find.byKey(const ValueKey('theme-apply')));
    await tester.pumpAndSettle();
    expect((await preferences.load()).theme.style, InterfaceStyle.liquidGlass);
    expect(vault.writes, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('failed save keeps applied style and allows retry', (
    tester,
  ) async {
    final vault = _Vault()..fail = true;
    final controller = ThemeController(
      AppPreferences(vault),
      const ComposeThemePreferences(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(ThemeSettingsPage(controller: controller)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('theme-style-liquidGlass')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('theme-style-liquidGlass')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-apply')));
    await tester.pumpAndSettle();
    expect(controller.settings.style, InterfaceStyle.material);
    expect(find.byType(SnackBar), findsOneWidget);
    vault.fail = false;
    await tester.tap(find.byKey(const ValueKey('theme-apply')));
    await tester.pumpAndSettle();
    expect(controller.settings.style, InterfaceStyle.liquidGlass);
    await tester.pumpWidget(const SizedBox());
  });
  for (final dark in [false, true]) {
    testWidgets('narrow large text style picker and sticky save: dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = ThemeController(
        null,
        const ComposeThemePreferences(style: InterfaceStyle.liquidGlass),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          ThemeSettingsPage(controller: controller),
          dark: dark,
          media: const MediaQueryData(
            size: Size(360, 900),
            textScaler: TextScaler.linear(1.6),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('theme-style-liquidGlass')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byKey(const ValueKey('theme-apply'))).dy,
        lessThan(900),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('theme-apply'))).width,
        greaterThan(250),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  for (final (reduced, contrast, expected) in [
    (false, false, 1),
    (true, false, 0),
    (false, true, 0),
  ]) {
    testWidgets(
      'navigation blur respects reduced=$reduced contrast=$contrast',
      (tester) async {
        await tester.pumpWidget(
          host(
            const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  height: 100,
                  child: LiquidGlassSurface(blur: true, child: Text('Surface')),
                ),
              ),
            ),
            reduced: reduced,
            media: MediaQueryData(
              size: const Size(800, 600),
              highContrast: contrast,
            ),
          ),
        );
        expect(find.byType(BackdropFilter), findsNWidgets(expected));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('scrolling cards have no per-item blur and retain taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Scaffold(
          body: ListView(
            children: [
              SurfaceBlock(
                child: TextButton(
                  onPressed: () => taps++,
                  child: const Text('Action'),
                ),
              ),
              for (var i = 0; i < 12; i++)
                SizedBox(
                  height: 280,
                  child: SubjectCard(
                    subject: Subject(id: i, title: 'Card $i'),
                    heroTag: 'fixture-$i',
                    onTap: () => taps++,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.tap(find.text('Action'));
    expect(taps, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'switching styles retains scroll and calendar request: width=$width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = _Calendar();
        await tester.pumpWidget(BangumiApp(repository: repo));
        await tester.pumpAndSettle();
        expect(repo.reads, 1);
        final scroll =
            find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first;
        await tester.drag(scroll, const Offset(0, -300));
        await tester.pumpAndSettle();
        final position = tester.state<ScrollableState>(scroll).position;
        final offset = position.pixels;
        expect(offset, greaterThan(0));
        final controller =
            AppThemeScope.maybeOf(tester.element(find.byType(DiscoverPage)))!;
        await controller.apply(
          controller.settings.copyWith(style: InterfaceStyle.liquidGlass),
        );
        await tester.pumpAndSettle();
        expect(repo.reads, 1);
        expect(position.pixels, closeTo(offset, 1));
        expect(find.byType(BackdropFilter), findsOneWidget);
        await controller.apply(
          controller.settings.copyWith(style: InterfaceStyle.material),
        );
        await tester.pumpAndSettle();
        expect(repo.reads, 1);
        expect(position.pixels, closeTo(offset, 1));
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  test('style labels are localized in all supported languages', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final strings = AppLocalizations(locale);
      for (final key in [
        'interfaceStyle',
        'styleMaterial',
        'styleLiquidGlassHint',
        'styleApplyHint',
        'glassAccessibilityHint',
      ]) {
        expect(strings.t(key), isNot(key));
      }
    }
  });
}
