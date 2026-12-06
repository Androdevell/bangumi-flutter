import 'dart:async';
import 'dart:io';

import 'package:bangumi_flutter/app/state/session_scope.dart';
import 'package:bangumi_flutter/app/theme_controller.dart';
import 'package:bangumi_flutter/core/paged.dart';
import 'package:bangumi_flutter/domain/repositories/episode_progress_repository.dart';
import 'package:bangumi_flutter/domain/repositories/nested_comment_repository.dart';
import 'package:bangumi_flutter/core/community_models.dart';
import 'package:bangumi_flutter/core/localization/app_localizations.dart';
import 'package:bangumi_flutter/data/bangumi_repository.dart';
import 'package:bangumi_flutter/core/models.dart';
import 'package:bangumi_flutter/core/subject_detail_models.dart';
import 'package:bangumi_flutter/features/subject/subject_detail_page.dart';
import 'package:bangumi_flutter/main.dart' as app;
import 'package:flutter/gestures.dart';
import 'package:bangumi_flutter/widgets/subject_card.dart';
import 'package:flutter/material.dart';
import 'package:bangumi_flutter/app/visual_style.dart';
import 'package:bangumi_flutter/features/profile/theme_settings_page.dart';
import 'package:bangumi_flutter/widgets/ios_navigation_glass.dart';
import 'package:path_provider/path_provider.dart';

// 云端模拟器通过沙盒文件确认已截图，再切换标签或继续滚动。
Future<void> main(List<String> args) async {
  app.main(args);
  final support = await getApplicationSupportDirectory();
  final signal = File('${support.path}/ios-glass-ready');
  final ack = File('${support.path}/ios-glass-captured');

  Future<void> capture(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 750));
    await signal.writeAsString(name, flush: true);
    await _waitFor(
      () async => await ack.exists() && await ack.readAsString() == name,
      timeout: const Duration(minutes: 5),
    );
  }

  if (const bool.fromEnvironment('VERIFY_COLLECTION')) {
    await _verifyCollection(capture);
    return;
  }

  final discover = await _waitFor(() async {
    final list = _scrollable('discover-scroll');
    return list != null &&
            list.hasContentDimensions &&
            list.maxScrollExtent > 400
        ? list
        : null;
  }, whileWaiting: (list) => list == null);
  final position = discover!;
  await capture('discover');
  final firstOffset = position.pixels;
  await position.animateTo(
    firstOffset + 280,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeInOut,
  );
  if (position.pixels <= firstOffset) throw StateError('发现页没有滚动');
  await capture('discover-scrolled');

  const tabs = [
    (4, 'profile', 'profile-scroll'),
    (1, 'timeline', 'timeline-scroll'),
    (3, 'rakuen', 'rakuen-scroll'),
    (2, 'browse', 'browse-scroll'),
  ];
  for (final (index, name, pageKey) in tabs) {
    final key = ValueKey('ios-tab-$index');
    await _tap(key, pointer: index + 10);
    await _waitFor(
      () async =>
          _find(key)?.widget is Semantics &&
          ((_find(key)!.widget as Semantics).properties.selected ?? false) &&
          _scrollable(pageKey) != null,
    );
    if (name == 'browse') {
      await _waitFor(() async {
        final list = _scrollable(pageKey);
        return list != null &&
                list.hasContentDimensions &&
                list.maxScrollExtent > 400
            ? list
            : null;
      }, whileWaiting: (list) => list == null);
    }
    await capture(name);
    if (name == 'profile') {
      final profile = _scrollable(pageKey)!;
      const tile = ValueKey('profile-theme-settings');
      for (var attempt = 0; _find(tile) == null && attempt < 16; attempt++) {
        final target = (profile.pixels + 380).clamp(
          0.0,
          profile.maxScrollExtent,
        );
        if (target == profile.pixels) break;
        await profile.animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
        );
      }
      final option = _find(tile);
      if (option == null) throw StateError('没有找到主题设置入口');
      final open = (option.widget as ListTile).onTap;
      if (open == null) throw StateError('主题设置入口不可用');
      open();
      final appearance = await _waitFor(
        () async =>
            _findWhere((element) => element.widget is ThemeSettingsPage),
        whileWaiting: (element) => element == null,
      );
      await capture('theme-settings');
      const white = ValueKey('theme-mode-pure-white');
      await _waitFor(() async => _find(white) != null);
      await _tap(white, pointer: 31);
      await _waitFor(() async => AppVisualStyle.usesPureWhite(_find(white)!));
      await capture('theme-white-preview');
      final apply =
          _find(const ValueKey('theme-apply'))!.widget as FilledButton;
      apply.onPressed!();
      final settings = appearance!.widget as ThemeSettingsPage;
      await _waitFor(() async => settings.controller.settings.pureWhite);
      await Navigator.of(appearance).maybePop();
      await _waitFor(
        () async =>
            _findWhere((element) => element.widget is ThemeSettingsPage) ==
            null,
      );
      const discoverKey = ValueKey('ios-tab-0');
      await _tap(discoverKey, pointer: 32);
      await _waitFor(() async {
        final tab = _find(discoverKey);
        return tab != null &&
            (tab.widget as Semantics).properties.selected == true &&
            Theme.of(tab).scaffoldBackgroundColor == Colors.white;
      });
      ScaffoldMessenger.of(_find(discoverKey)!).removeCurrentSnackBar();
      final list = _scrollable('discover-scroll');
      list?.jumpTo(0);
      await capture('discover-white');
      const menu = ValueKey('discover-more');
      const refreshItem = ValueKey('discover-menu-refresh');
      await _waitFor(() async => _find(menu) != null);
      await _tap(menu, pointer: 34);
      final item = await _waitFor(
        () async => _find(refreshItem),
        whileWaiting: (item) => item == null,
      );
      await capture('discover-menu');
      await Navigator.of(item!).maybePop();
      await _waitFor(() async => _find(refreshItem) == null);
    }
  }
  const browseSearch = ValueKey('browse-search');
  await _waitFor(() async => _find(browseSearch) != null);
  await _tap(browseSearch, pointer: 33);
  final inputField = await _waitFor(() async {
    final root = _find(const ValueKey('search-query'));
    if (root == null) return null;
    return _findWhere(
          (element) =>
              element is StatefulElement && element.state is EditableTextState,
          root: root,
        )
        as StatefulElement?;
  }, whileWaiting: (element) => element == null);
  final editable = inputField!.state as EditableTextState;
  await _waitFor(() async => editable.widget.focusNode.hasFocus);
  editable.updateEditingValue(
    const TextEditingValue(
      text: '春',
      selection: TextSelection.collapsed(offset: 1),
    ),
  );
  await _waitFor(
    () async =>
        _findWhere((element) {
          final widget = element.widget;
          return widget is PosterArt && widget.cacheWidth == 250;
        }) !=
        null,
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await capture('search-results');
  await Navigator.of(inputField).maybePop();
  await _waitFor(() async => _find(const ValueKey('search-query')) == null);

  await _scrollable('browse-scroll')!.animateTo(
    260,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeInOut,
  );
  final context = _find(const ValueKey('ios-tab-2'))!;
  final card = _findWhere((element) {
    final widget = element.widget;
    if (widget is! SubjectCard || !widget.heroTag.startsWith('browse-')) {
      return false;
    }
    final box = element.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final y = box.localToGlobal(box.size.center(Offset.zero)).dy;
    final height = MediaQuery.sizeOf(element).height;
    return y > height * .12 && y < height * .75;
  });
  if (card == null) throw StateError('没有找到可见的条目卡片');
  (card.widget as SubjectCard).onTap();
  final summary = await _waitFor(
    () async => _find(const ValueKey('subject-tab-detail0')),
    whileWaiting: (e) => e == null,
  );
  await capture('live-subject');
  await Navigator.of(summary!).maybePop();
  await _waitFor(
    () async => _find(const ValueKey('subject-tab-detail0')) == null,
  );
  final repo = _CommentPreviewRepository();
  unawaited(
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => SubjectDetailPage(
              subject: _CommentPreviewRepository.subject,
              heroTag: 'glass-smoke-subject',
              repository: repo,
            ),
      ),
    ),
  );
  const chapters = ValueKey('subject-tab-detail1');
  await _waitFor(() async => _find(chapters) != null);
  await capture('subject');
  await _tap(chapters, pointer: 17);
  const firstEpisode = ValueKey('episode-progress-1');
  final episodeRow = await _waitFor(() async {
    final list = _find(const PageStorageKey('episode-progress-list'));
    return list == null
        ? null
        : _findWhere(
          (element) => element.widget.key == firstEpisode,
          root: list,
        );
  }, whileWaiting: (element) => element == null);
  await capture('chapters');
  await _tap(firstEpisode, pointer: 18, target: episodeRow);
  const discussion = ValueKey('episode-open-comments');
  await _waitFor(() async => _find(discussion) != null);
  await capture('episode-actions');
  await _tap(discussion, pointer: 19);
  const entry = ValueKey('comment-entry');
  const input = ValueKey('comment-input');
  await _waitFor(() async => _scrollable('comments-scroll') != null);
  await capture('comment-entry');
  await _tap(entry, pointer: 20);
  await _waitFor(() async => _find(input) != null);
  await capture('comment-editor');
  await Navigator.of(_find(input)!).maybePop();
  await _waitFor(() async => _find(input) == null);
  await capture('comment-closed');
  await _waitFor(
    () async =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark,
  );
  final appearance = AppThemeScope.maybeOf(_find(entry)!);
  if (appearance != null) {
    await appearance.apply(
      appearance.settings.copyWith(mode: ThemeMode.dark, pureWhite: false),
    );
  }
  await _waitFor(
    () async => Theme.of(_find(entry)!).brightness == Brightness.dark,
  );
  await capture('comment-dark');
}

Future<void> _verifyCollection(Future<void> Function(String) capture) async {
  final home =
      (await _waitFor(
        () async => _find(const ValueKey('ios-tab-0')),
        whileWaiting: (element) => element == null,
      ))!;
  final appearance = AppThemeScope.maybeOf(home)!;
  final repo = _CommentPreviewRepository();
  unawaited(
    Navigator.of(home).push<void>(
      MaterialPageRoute(
        builder:
            (_) => SubjectDetailPage(
              subject: _CommentPreviewRepository.subject,
              heroTag: 'glass-smoke-collection',
              repository: repo,
            ),
      ),
    ),
  );
  final strings = AppLocalizations.of(home);
  final bookmark =
      (await _waitFor(
        () async => _findWhere((element) {
          final widget = element.widget;
          return widget is IconButton &&
              widget.tooltip == strings.t('detail14');
        }),
        whileWaiting: (element) => element == null,
      ))!;
  int pointer = 60;
  for (final (name, mode, pureWhite) in [
    ('light', ThemeMode.light, false),
    ('white', ThemeMode.light, true),
    ('dark', ThemeMode.dark, false),
  ]) {
    await appearance.apply(
      appearance.settings.copyWith(mode: mode, pureWhite: pureWhite),
    );
    final brightness =
        mode == ThemeMode.dark ? Brightness.dark : Brightness.light;
    await _waitFor(
      () async =>
          Theme.of(bookmark).brightness == brightness &&
          AppVisualStyle.usesPureWhite(bookmark) == pureWhite,
    );
    await _tapTarget(bookmark, pointer++);
    final field =
        (await _waitFor(
          () async => _findWhere((element) => element.widget is TextFormField),
          whileWaiting: (element) => element == null,
        ))!;
    if (Theme.of(field).brightness != brightness ||
        AppVisualStyle.usesPureWhite(field) != pureWhite ||
        !IosGlassSurface.enabled(field) ||
        field.findAncestorWidgetOfExactType<IosGlassSurface>() == null) {
      throw StateError('收藏编辑器未使用预期的原生玻璃或主题：$name');
    }
    await capture('collection-$name');
    final save = mode == ThemeMode.dark;
    final label = strings.t(save ? 'detail23' : 'cancel');
    final button =
        _findWhere((element) {
          final widget = element.widget;
          return widget is Text && widget.data == label;
        })!;
    await Scrollable.ensureVisible(button);
    await _tapTarget(button, pointer++);
    await _waitFor(
      () async =>
          _findWhere((element) => element.widget is TextFormField) == null &&
          repo.collectionSaves == (save ? 1 : 0),
    );
  }
  await capture('collection-saved');
}

Future<void> _tap(Key key, {required int pointer, Element? target}) async {
  await _tapTarget(target ?? _find(key), pointer);
}

Future<void> _tapTarget(Element? target, int pointer) async {
  final renderBox = target?.findRenderObject() as RenderBox?;
  if (renderBox == null) throw StateError('按钮不可用');
  final point = renderBox.localToGlobal(renderBox.size.center(Offset.zero));
  final viewId =
      WidgetsBinding.instance.platformDispatcher.implicitView!.viewId;
  GestureBinding.instance.handlePointerEvent(
    PointerDownEvent(pointer: pointer, position: point, viewId: viewId),
  );
  await Future<void>.delayed(const Duration(milliseconds: 110));
  GestureBinding.instance.handlePointerEvent(
    PointerUpEvent(pointer: pointer, position: point, viewId: viewId),
  );
}

// 只给模拟器截图提供本地账号状态，不发出评论、登录或其他网络请求。
class _CommentPreviewRepository
    implements
        BangumiRepository,
        EpisodeProgressFeature,
        EpisodeProgressRepository,
        NestedCommentRepository {
  int collectionSaves = 0;

  @override
  Future<void> updateSubjectCollection(
    int subjectId, {
    required int type,
    required int rate,
    required String comment,
    required bool isPrivate,
    bool wasCollected = true,
  }) async {
    collectionSaves++;
  }

  @override
  final ChangeNotifier collectionChanges = ChangeNotifier();

  @override
  Listenable get sessionChanges => collectionChanges;

  @override
  EpisodeProgressRepository get episodeProgress => this;

  @override
  SessionScope get scope =>
      const SessionScope(username: 'preview', accountId: 1, epoch: 0);

  @override
  Future<bool> isCollected(int subjectId, {bool fresh = false}) async => true;

  static final _episodes = List.generate(
    12,
    (index) => SubjectEpisode.fromJson({
      'id': index + 1,
      'sort': index + 1,
      'name_cn': index == 0 ? '放学后的站台' : '第 ${index + 1} 话',
      'airdate': index == 0 ? '2026-04-09' : '',
      'comment': 12,
      'duration': '24 分钟',
    }),
  );

  @override
  Future<Paged<SubjectEpisode>> load(
    int subjectId, {
    int offset = 0,
    bool fresh = false,
  }) async => Paged(
    items: _episodes,
    offset: offset,
    limit: 20,
    total: _episodes.length,
  );

  static const subject = Subject(
    id: 1,
    title: '春の回声',
    originalTitle: '春のこだま',
    type: 2,
    airDate: '2026-04-09',
    episodes: 12,
    summary: '春季开学的第一天，她在放学后的车站听见了熟悉的旋律。',
  );
  @override
  Future<SubjectDetailData> fetchSubjectDetails(int id) async =>
      SubjectDetailData(
        subject: subject,
        infobox: const [],
        tags: const [],
        ratingDistribution: const [],
        collectionCounts: const {},
        previews: const [],
        comments: const [],
        characters: const [],
        staffs: const [],
        relations: const [],
        indexes: const [],
        reviews: const [],
        topics: const [],
        episodes: _episodes,
      );
  @override
  Future<List<CommunityReply>> fetchEpisodeComments(int episodeId) async =>
      List.generate(
        12,
        (i) => CommunityReply.fromJson({
          'id': i + 1,
          'user': {
            'username': i == 0 ? 'preview' : 'reader$i',
            'nickname': i == 0 ? '春日邮局' : '放映室 $i',
          },
          'content':
              i == 0 ? '很喜欢站台那段留白，列车开走之后，才听清背景里的旋律。' : '这一话的分镜很有意思，期待下一集。',
          'createdAt': 1796432400 + i * 60,
          if (i == 0)
            'replies': [
              {
                'id': 101,
                'user': {'username': 'reader', 'nickname': '月见'},
                'content': '同感，最后一个远景特别耐看。',
                'createdAt': 1796436000,
              },
            ],
        }),
      );
  @override
  bool get isLoggedIn => true;

  @override
  String get currentUsername => 'preview';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Element? _find(Key key) => _findWhere((element) => element.widget.key == key);

Element? _findWhere(bool Function(Element) match, {Element? root}) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (match(element)) {
      found = element;
    } else {
      element.visitChildren(visit);
    }
  }

  final start = root ?? WidgetsBinding.instance.rootElement;
  if (start != null) visit(start);
  return found;
}

ScrollPosition? _scrollable(String key) {
  final list = _find(PageStorageKey(key));
  ScrollPosition? position;
  void visit(Element element) {
    if (position != null) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      position = (element.state as ScrollableState).position;
    } else {
      element.visitChildren(visit);
    }
  }

  if (list != null) visit(list);
  return position;
}

Future<T> _waitFor<T>(
  Future<T> Function() probe, {
  bool Function(T)? whileWaiting,
  Duration timeout = const Duration(seconds: 90),
}) async {
  final elapsed = Stopwatch()..start();
  while (elapsed.elapsed < timeout) {
    final value = await probe();
    if (!(whileWaiting?.call(value) ?? value == false)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw StateError('等待模拟器页面超时');
}
