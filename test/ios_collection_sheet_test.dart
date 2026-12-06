import 'package:bangumi_flutter/app/app_theme.dart';
import 'package:bangumi_flutter/core/localization/app_localizations.dart';
import 'package:bangumi_flutter/core/models.dart';
import 'package:bangumi_flutter/core/settings/theme_preferences.dart';
import 'package:bangumi_flutter/core/subject_detail_models.dart';
import 'package:bangumi_flutter/data/bangumi_repository.dart';
import 'package:bangumi_flutter/features/subject/subject_detail_page.dart';
import 'package:bangumi_flutter/widgets/glass_sheet.dart';
import 'package:bangumi_flutter/widgets/ios_navigation_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends Fake implements BangumiRepository {
  static const subject = Subject(id: 1, title: 'Collection fixture', type: 1);
  int saves = 0;
  String? savedComment;
  @override
  bool get isLoggedIn => true;
  @override
  Future<SubjectDetailData> fetchSubjectDetails(int id) async =>
      SubjectDetailData.fromSubjectJson(
        json: {'id': 1, 'name': subject.title, 'type': 1},
        episodes: [],
        previews: [],
        comments: [],
        characters: [],
        staffs: [],
        relations: [],
        indexes: [],
        reviews: [],
        topics: [],
      );
  @override
  Future<void> updateSubjectCollection(
    int subjectId, {
    required int type,
    required int rate,
    required String comment,
    required bool isPrivate,
    bool wasCollected = false,
  }) async {
    saves++;
    savedComment = comment;
  }
}

void main() {
  for (final mode in ['light', 'white', 'dark']) {
    testWidgets('detail collection entry cancels and saves in $mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repository();
      final theme = (mode == 'dark'
              ? AppTheme.dark(style: InterfaceStyle.liquidGlass)
              : AppTheme.light(
                style: InterfaceStyle.liquidGlass,
                pureWhite: mode == 'white',
              ))
          .copyWith(platform: TargetPlatform.iOS);
      final strings = AppLocalizations(const Locale('zh'));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: SubjectDetailPage(
            subject: _Repository.subject,
            heroTag: 'fixture',
            repository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> open() async {
        await tester.tap(find.byTooltip(strings.t('detail14')));
        await tester.pumpAndSettle();
      }

      await open();
      final surface = tester.widget<IosGlassSurface>(
        find.byType(IosGlassSurface).last,
      );
      expect(
        surface.lightTintOpacity,
        mode == 'dark'
            ? null
            : mode == 'white'
            ? .72
            : .64,
      );
      final sheetContext = tester.element(find.byType(TextFormField));
      final route = ModalRoute.of(sheetContext)! as ModalBottomSheetRoute;
      expect(
        route.barrierColor,
        mode == 'dark' ? Colors.black54 : Colors.black.withValues(alpha: .12),
      );
      expect(Theme.of(sheetContext).brightness, theme.brightness);
      expect(
        Theme.of(sheetContext).colorScheme.onSurface.computeLuminance(),
        mode == 'dark' ? greaterThan(.5) : lessThan(.1),
      );
      await tester.enterText(find.byType(TextFormField), 'discarded');
      await tester.ensureVisible(find.text(strings.t('cancel')));
      await tester.tap(find.text(strings.t('cancel')));
      await tester.pumpAndSettle();
      expect(repo.saves, 0);
      await open();
      await tester.enterText(find.byType(TextFormField), 'saved from detail');
      await tester.ensureVisible(find.text(strings.t('detail23')));
      await tester.tap(find.text(strings.t('detail23')));
      await tester.pumpAndSettle();
      expect(repo.saves, 1);
      expect(repo.savedComment, 'saved from detail');
      expect(find.byType(TextFormField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ordinary glass sheets retain their material and scrim', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(
          style: InterfaceStyle.liquidGlass,
        ).copyWith(platform: TargetPlatform.iOS),
        home: Builder(
          builder:
              (context) => Scaffold(
                body: TextButton(
                  onPressed:
                      () => showGlassSheet<void>(
                        context: context,
                        builder: (_) => const Text('ordinary'),
                      ),
                  child: const Text('open'),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IosGlassSurface>(find.byType(IosGlassSurface))
          .lightTintOpacity,
      isNull,
    );
    expect(
      (ModalRoute.of(tester.element(find.text('ordinary')))!
              as ModalBottomSheetRoute)
          .barrierColor,
      Colors.black54,
    );
    expect(tester.takeException(), isNull);
  });
}
