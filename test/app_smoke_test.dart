import 'package:bangumi_flutter/core/localization/app_localizations.dart';
import 'package:bangumi_flutter/app/app_theme.dart';
import 'package:bangumi_flutter/core/settings/theme_preferences.dart';
import 'package:bangumi_flutter/features/search/subject_search_page.dart';
import 'package:bangumi_flutter/widgets/ios_navigation_glass.dart';
import 'package:bangumi_flutter/app/bangumi_app.dart';
import 'package:bangumi_flutter/core/models.dart';
import 'package:bangumi_flutter/core/community_models.dart';
import 'package:bangumi_flutter/core/subject_detail_models.dart';
import 'package:bangumi_flutter/data/bangumi_repository.dart';
import 'package:bangumi_flutter/features/browse/browse_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'iOS floats all five destinations in the classic theme',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(BangumiApp(repository: _FakeRepository()));
      await tester.pumpAndSettle();

      final main = find.byKey(const ValueKey('ios-navigation-main'));
      final mainBounds = tester.getRect(main);
      expect(mainBounds.left, greaterThan(0));
      expect(mainBounds.right, lessThan(390));
      expect(mainBounds.bottom, lessThan(844));
      expect(find.byKey(const ValueKey('ios-navigation-browse')), findsNothing);
      for (final label in ['发现', '时间线', '浏览', '超展开', '我的']) {
        expect(find.descendant(of: main, matching: find.text(label)), findsOne);
      }
      await tester.tap(find.text('浏览'));
      await tester.pumpAndSettle();
      expect(find.byType(BrowsePage), findsOne);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'compact iOS tabs and browse grid fit larger text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(BangumiApp(repository: _FakeRepository()));
      await tester.pumpAndSettle();
      for (final index in [1, 2]) {
        await tester.tap(find.byKey(ValueKey('ios-tab-$index')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      final grid = tester.widget<SliverGrid>(
        find.descendant(
          of: find.byType(BrowsePage),
          matching: find.byType(SliverGrid),
        ),
      );
      expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        1,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'iOS feed filters use muted fills and still change the active filter',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BangumiApp(
          repository: _FakeRepository(),
          initialTheme: const ComposeThemePreferences(
            style: InterfaceStyle.liquidGlass,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discover-brand')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ios-tab-1')));
      await tester.pumpAndSettle();
      final timeline = find.byKey(const ValueKey('timeline-filters'));
      expect(
        find.ancestor(of: timeline, matching: find.byType(IosGlassSurface)),
        findsNothing,
      );
      final segment = tester.widget<SegmentedButton<int>>(timeline);
      expect(
        segment.style!.backgroundColor!.resolve({WidgetState.selected})!.a,
        lessThan(.15),
      );
      await tester.tap(find.text('吐槽'));
      await tester.pumpAndSettle();
      expect(tester.widget<SegmentedButton<int>>(timeline).selected, {2});

      await tester.tap(find.byKey(const ValueKey('ios-tab-3')));
      await tester.pumpAndSettle();
      final categories = find.byKey(const ValueKey('rakuen-filters'));
      expect(
        find.descendant(of: categories, matching: find.byType(IosGlassSurface)),
        findsNothing,
      );
      final group = find.widgetWithText(ChoiceChip, '小组');
      await tester.tap(group);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(group).selected, isTrue);
      expect(
        tester.widget<ChoiceChip>(group).color!.resolve({
          WidgetState.selected,
        })!.a,
        lessThan(.15),
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '我的小组'))
            .onSelected,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'iOS Discover more menu is anchored below its button and still runs both actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _FakeRepository();
      await tester.pumpWidget(
        BangumiApp(
          repository: repository,
          initialTheme: const ComposeThemePreferences(
            style: InterfaceStyle.liquidGlass,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final more = find.byKey(const ValueKey('discover-more'));
      final anchor = tester.getRect(more);
      final refresh = find.byKey(const ValueKey('discover-menu-refresh'));
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(refresh).dy,
        greaterThanOrEqualTo(anchor.bottom),
      );
      final previousReads = repository.calendarReads;
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(repository.calendarReads, previousReads + 1);

      await tester.tap(more);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discover-menu-openLink')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byKey(const ValueKey('ios-tab-4')));
      await tester.pumpAndSettle();
      final inbox = find.byKey(const ValueKey('profile-inbox-actions'));
      expect(inbox, findsOneWidget);
      expect(
        find.ancestor(of: inbox, matching: find.byType(IosGlassSurface)),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'iOS browse uses an opaque search button that opens the scoped search',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(
            style: InterfaceStyle.liquidGlass,
            pureWhite: true,
          ),
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(body: BrowsePage(repository: _FakeRepository())),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('browse-search'));
      final button = tester.widget<TextButton>(search);
      final background = button.style!.backgroundColor!.resolve({});
      expect(background?.a, 1);
      expect(background, isNot(Colors.white));
      expect(
        find.ancestor(of: search, matching: find.byType(IosGlassSurface)),
        findsNothing,
      );
      expect(find.byType(EditableText), findsNothing);

      await tester.tap(find.text('书籍'));
      await tester.pumpAndSettle();
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SubjectSearchPage>(find.byType(SubjectSearchPage)).type,
        1,
      );
      expect(find.byKey(const ValueKey('search-query')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(search, findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('shows the adaptive Bangumi shell', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(BangumiApp(repository: _FakeRepository()));
    await tester.pumpAndSettle();

    expect(find.text('发现'), findsWidgets);
    expect(find.text('今日放送'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });
}

class _FakeRepository implements BangumiRepository {
  @override
  final Listenable collectionChanges = ChangeNotifier();

  @override
  int effectiveSubjectCollectionCount(String username, int serverCount) =>
      serverCount;

  @override
  bool get isLoggedIn => false;

  @override
  String get currentUsername => '';
  static const subject = Subject(
    id: 1,
    title: '测试动画',
    subtitle: 'TV · 2026-09-13',
    score: 8.5,
    episodes: 12,
    type: 2,
  );

  int calendarReads = 0;

  @override
  Future<Map<String, List<Subject>>> fetchCalendar() async {
    calendarReads++;
    return {
      for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
        day: [subject],
    };
  }

  @override
  Future<List<Subject>> fetchSubjects({
    required int type,
    required String sort,
    int page = 1,
  }) async => [subject];

  @override
  Future<Subject> fetchSubject(int id) async => subject;

  @override
  Future<SubjectDetailData> fetchSubjectDetails(int id) async =>
      const SubjectDetailData(
        subject: subject,
        infobox: [],
        tags: [],
        ratingDistribution: [],
        collectionCounts: {},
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
  Future<List<TimelineEntry>> fetchTimeline({
    String mode = 'all',
    int? category,
  }) async => [];

  @override
  Future<List<Topic>> fetchTopics({String type = 'all'}) async => [];

  @override
  Future<TopicDetailData> fetchTopicDetails(Topic topic) =>
      throw UnimplementedError();

  @override
  Future<void> createTopicReply(Topic topic, String content) async {}

  @override
  Future<List<Subject>> fetchTrending({int type = 2, int limit = 20}) async => [
    subject,
  ];

  @override
  Future<List<Subject>> searchSubjects(String keyword, {int? type}) async => [
    subject,
  ];

  @override
  Future<UserProfileData> fetchUserProfile(String username) =>
      throw UnimplementedError();

  @override
  Future<CharacterDetailData> fetchCharacterDetails(int id) =>
      throw UnimplementedError();

  @override
  Future<PersonDetailData> fetchPersonDetails(int id) =>
      throw UnimplementedError();

  @override
  Future<List<CommunityReply>> fetchEpisodeComments(int episodeId) async => [];

  @override
  Future<void> createEpisodeComment(int episodeId, String content) async {}

  @override
  Future<List<CommunityReply>> fetchPersonComments(int personId) async => [];

  @override
  Future<void> updateSubjectCollection(
    int subjectId, {
    required int type,
    required int rate,
    required String comment,
    required bool isPrivate,
    bool wasCollected = true,
  }) async {}

  @override
  Future<void> updateEpisodeProgress(
    int episodeId,
    int type, {
    bool batch = false,
  }) async {}

  @override
  Future<void> toggleCharacterCollection(
    int characterId,
    bool collected,
  ) async {}

  @override
  Future<void> toggleFriend(String username, bool isFriend) async {}

  @override
  Future<void> setEpisodeCommentReaction(int commentId, String? value) async {}

  @override
  Future<void> setSubjectCommentReaction(int commentId, String? value) async {}

  @override
  Future<void> setTopicPostReaction(
    String topicType,
    int postId,
    String? value,
  ) async {}

  @override
  Future<void> setTimelineReaction(int timelineId, String? value) async {}

  @override
  void close() {}
}
