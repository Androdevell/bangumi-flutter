import 'dart:async';
import '../domain/models/cache_usage.dart';
import '../app/state/session_scope.dart';
import '../domain/repositories/private_message_repository.dart';
import 'repositories/remote_private_message_repository.dart';
import 'package:html/parser.dart' as html;
import '../domain/repositories/index_repository.dart';
import 'package:flutter/foundation.dart';

import '../core/models.dart';
import '../core/cache/calendar_snapshot.dart';
import '../core/paged.dart';
import '../core/community_models.dart';
import '../core/network/api_client.dart';
import '../core/network/third_party_preview_service.dart';
import '../core/subject_detail_models.dart';
import '../app/state/app_state_coordinator.dart';
import '../domain/models/collection_models.dart';
import '../domain/repositories/collection_repository.dart';
import '../domain/repositories/user_repository.dart';
import '../domain/use_cases/collection_save_use_case.dart';
import 'repositories/remote_collection_repository.dart';
import 'repositories/remote_user_repository.dart';
import '../domain/repositories/episode_progress_repository.dart';
import '../domain/repositories/tag_repository.dart';
import '../domain/repositories/blog_repository.dart';
import '../domain/models/blog.dart';
import 'repositories/remote_episode_progress_repository.dart';
import '../domain/repositories/nested_comment_repository.dart';
import '../domain/repositories/group_repository.dart';
import 'repositories/remote_group_repository.dart';
import '../domain/repositories/account_settings_repository.dart';
import 'repositories/remote_account_settings_repository.dart';
import '../domain/repositories/privacy_repository.dart';
import 'repositories/remote_privacy_repository.dart';
import '../domain/repositories/notification_repository.dart';
import 'repositories/remote_notification_repository.dart';

abstract interface class BangumiRepository {
  bool get isLoggedIn;
  String get currentUsername;
  Listenable get collectionChanges;
  int effectiveSubjectCollectionCount(String username, int serverCount);
  Future<Map<String, List<Subject>>> fetchCalendar();
  Future<List<Subject>> fetchTrending({int type = 2, int limit = 20});
  Future<List<Subject>> fetchSubjects({
    required int type,
    required String sort,
    int page = 1,
  });
  Future<List<Subject>> searchSubjects(String keyword, {int? type});
  Future<Subject> fetchSubject(int id);
  Future<SubjectDetailData> fetchSubjectDetails(int id);
  Future<List<TimelineEntry>> fetchTimeline({
    String mode = 'all',
    int? category,
  });
  Future<List<Topic>> fetchTopics({String type = 'all'});
  Future<TopicDetailData> fetchTopicDetails(Topic topic);
  Future<void> createTopicReply(Topic topic, String content);
  Future<UserProfileData> fetchUserProfile(String username);
  Future<CharacterDetailData> fetchCharacterDetails(int id);
  Future<PersonDetailData> fetchPersonDetails(int id);
  Future<List<CommunityReply>> fetchEpisodeComments(int episodeId);
  Future<void> createEpisodeComment(int episodeId, String content);
  Future<List<CommunityReply>> fetchPersonComments(int personId);
  Future<void> updateSubjectCollection(
    int subjectId, {
    required int type,
    required int rate,
    required String comment,
    required bool isPrivate,
    bool wasCollected = true,
  });
  Future<void> updateEpisodeProgress(
    int episodeId,
    int type, {
    bool batch = false,
  });
  Future<void> toggleCharacterCollection(int characterId, bool collected);
  Future<void> toggleFriend(String username, bool isFriend);
  Future<void> setEpisodeCommentReaction(int commentId, String? value);
  Future<void> setSubjectCommentReaction(int commentId, String? value);
  Future<void> setTopicPostReaction(
    String topicType,
    int postId,
    String? value,
  );
  Future<void> setTimelineReaction(int timelineId, String? value);
  void close();
}

abstract interface class SubjectPagingRepository {
  Future<Paged<Subject>> fetchSubjectPage({
    required int type,
    required String sort,
    int page = 1,
  });
  Future<Paged<Subject>> searchSubjectPage(
    String keyword, {
    int? type,
    int offset = 0,
  });
}

abstract interface class RefreshableRepository {
  void invalidateCache();
}

abstract interface class SubjectPreviewRepository {
  ThirdPartyPreviewService get previewService;
}

abstract interface class CollectionFeatureRepository {
  CollectionRepository get collections;
  UserRepository get users;
  CollectionSaveUseCase get saveCollection;
}

abstract interface class DetailSectionsRepository {
  Future<SubjectDetailData> fetchSubjectBase(int id);
  Future<SubjectDetailData> fetchSubjectSection(int id, String section);
  Future<UserProfileData> fetchUserBase(String username);
  Future<UserProfileData> fetchUserSection(String username, String section);
}

abstract interface class CalendarSnapshotRepository {
  Future<ComposeCalendarSnapshot?> readCalendarSnapshot();
  Future<Map<String, List<Subject>>> refreshCalendar();
}

abstract interface class EpisodeMetadataRepository {
  Future<SubjectEpisode> fetchEpisode(int id);
}

abstract interface class CommentCacheRepository {
  void invalidateCommentReads({int? episodeId, Topic? topic});
}

Future<CommunityUser> fetchUserSummary(
  BangumiRepository repository,
  String username, {
  bool fresh = false,
}) =>
    repository is CollectionFeatureRepository
        ? (repository as CollectionFeatureRepository).users.fetchUser(
          username,
          fresh: fresh,
        )
        : repository.fetchUserProfile(username).then((profile) => profile.user);

bool collectionCountIsSyncing(BangumiRepository repository, String username) =>
    repository is CollectionFeatureRepository &&
    (repository as CollectionFeatureRepository).users.isCollectionCountSyncing(
      username,
    );

ThirdPartyPreviewService? previewServiceFor(BangumiRepository repository) =>
    repository is SubjectPreviewRepository
        ? (repository as SubjectPreviewRepository).previewService
        : null;

void invalidateRepositoryCache(BangumiRepository repository) {
  if (repository is RefreshableRepository) {
    (repository as RefreshableRepository).invalidateCache();
  }
}

Future<Paged<Subject>> subjectPage(
  BangumiRepository repository, {
  required int type,
  required String sort,
  int page = 1,
}) async {
  if (repository is SubjectPagingRepository) {
    return (repository as SubjectPagingRepository).fetchSubjectPage(
      type: type,
      sort: sort,
      page: page,
    );
  }
  return Paged(
    items: await repository.fetchSubjects(type: type, sort: sort, page: page),
    offset: (page - 1) * 20,
    limit: 20,
  );
}

Future<Paged<Subject>> searchPage(
  BangumiRepository repository,
  String keyword, {
  int? type,
  int offset = 0,
}) async {
  if (repository is SubjectPagingRepository) {
    return (repository as SubjectPagingRepository).searchSubjectPage(
      keyword,
      type: type,
      offset: offset,
    );
  }
  if (offset > 0) return Paged(items: const [], offset: offset, limit: 30);
  final items = await repository.searchSubjects(keyword, type: type);
  return Paged(items: items, offset: 0, limit: 30, total: items.length);
}

abstract interface class PeopleSearchRepository {
  Future<Paged<PersonEntry>> searchPersons(
    String keyword, {
    required int offset,
  });
  Future<Paged<CharacterEntry>> searchCharacters(
    String keyword, {
    required int offset,
  });
}

class RemoteBangumiRepository
    implements
        BangumiRepository,
        ResponseCacheMaintenance,
        TagRepository,
        BlogRepository,
        BlogPhotoRepository,
        BlogCommentRepository,
        IndexRepository,
        PrivateMessageFeature,
        EpisodeMetadataRepository,
        SubjectPagingRepository,
        PeopleSearchRepository,
        CollectionFeatureRepository,
        DetailSectionsRepository,
        CalendarSnapshotRepository,
        CommentCacheRepository,
        EpisodeProgressFeature,
        NestedCommentRepository,
        GroupFeature,
        AccountSettingsFeature,
        PrivacyFeature,
        NotificationFeature,
        SubjectPreviewRepository,
        RefreshableRepository {
  RemoteBangumiRepository({
    ApiClient? apiClient,
    ThirdPartyPreviewService? previewService,
    this.calendarStore,
  }) : _api = apiClient ?? ApiClient(),
       previewService = previewService ?? ThirdPartyPreviewService() {
    collections = RemoteCollectionRepository(_api);
    users = RemoteUserRepository(_api);
    saveCollection = CollectionSaveUseCase(collections, users);
    _coordinator = AppStateCoordinator(collections, users);
    _collectionSubscription = collections.changes.listen((_) {
      _collectionChanges.value++;
    });
  }

  @override
  final ThirdPartyPreviewService previewService;

  final ApiClient _api;
  @override
  late final PrivateMessageRepository messages = RemotePrivateMessageRepository(
    _api,
  );
  @override
  late final NotificationRepository notifications =
      RemoteNotificationRepository(_api);
  @override
  late final PrivacyRepository privacy = RemotePrivacyRepository(_api);
  @override
  late final AccountSettingsRepository accountSettings =
      RemoteAccountSettingsRepository(
        _api,
        onChanged: () => _collectionChanges.value++,
      );
  @override
  late final GroupRepository groups = RemoteGroupRepository(_api);
  @override
  late final EpisodeProgressRepository episodeProgress =
      RemoteEpisodeProgressRepository(
        _api,
        collectionChanges: _collectionChanges,
        onChanged: () => _collectionChanges.value++,
      );
  @override
  void invalidateCommentReads({int? episodeId, Topic? topic}) {
    if (episodeId != null) {
      _api.invalidateResources({'p1/episodes/$episodeId/comments'});
    }
    if (topic != null) {
      final owner = topic.type == 'group' ? 'groups' : 'subjects';
      _api.invalidateResources({'p1/$owner/-/topics/${topic.id}'});
    }
  }

  final CalendarSnapshotStore? calendarStore;
  final ValueNotifier<int> _collectionChanges = ValueNotifier(0);
  @override
  late final RemoteCollectionRepository collections;
  @override
  late final RemoteUserRepository users;
  @override
  late final CollectionSaveUseCase saveCollection;
  late final AppStateCoordinator _coordinator;
  late final StreamSubscription<Object> _collectionSubscription;
  bool _closed = false;
  int _cacheRevision = 0;
  @override
  int get cachedResponseBytes => _api.cachedResponseBytes;
  @override
  void clearResponseCache() => invalidateCache();
  final Map<String, ({DateTime at, Future<Paged<Subject>> request})>
  _searchCache = {};

  @override
  void invalidateCache() {
    _cacheRevision++;
    _api.clearCache();
    _searchCache.clear();
  }

  @override
  bool get isLoggedIn => _api.isLoggedIn;

  @override
  String get currentUsername => _api.currentUsername;

  @override
  Listenable get collectionChanges => _collectionChanges;

  @override
  int effectiveSubjectCollectionCount(String username, int serverCount) {
    return users.effectiveCollectionCount(username, serverCount);
  }

  @override
  Future<Map<String, List<Subject>>> fetchCalendar() async {
    final revision = _cacheRevision;
    final json = await _api.publicCalendar();
    final result = _parseCalendar(json);
    if (calendarStore != null && revision == _cacheRevision) {
      unawaited(calendarStore!.write(json as Map).catchError((Object _) {}));
    }
    return result;
  }

  Map<String, List<Subject>> _parseCalendar(dynamic json) {
    if (json is! Map) throw const ApiException('每日放送数据格式不正确');
    return json.map((key, value) {
      final items = value is List ? value : const [];
      return MapEntry(
        '$key',
        items.map(_subjectFromWrapper).where((item) => item.id > 0).toList(),
      );
    });
  }

  @override
  Future<ComposeCalendarSnapshot?> readCalendarSnapshot() async {
    final stored = await calendarStore?.read();
    if (stored == null) return null;
    try {
      return ComposeCalendarSnapshot(_parseCalendar(stored.data), stored.at);
    } on Object {
      return null;
    }
  }

  @override
  Future<Map<String, List<Subject>>> refreshCalendar() async {
    _api.invalidateResources({'p1/calendar'});
    return fetchCalendar();
  }

  @override
  Future<SubjectDetailData> fetchSubjectBase(int id) async =>
      SubjectDetailData.fromSubjectJson(
        json: await _fetchSubjectJson(id),
        episodes: const [],
        previews: const [],
        comments: const [],
        characters: const [],
        staffs: const [],
        relations: const [],
        indexes: const [],
        reviews: const [],
        topics: const [],
      );

  @override
  Future<SubjectDetailData> fetchSubjectSection(int id, String section) async {
    final json = await _fetchSubjectJson(id);
    return SubjectDetailData.fromSubjectJson(
      json: json,
      episodes:
          section == 'episodes'
              ? await _fetchItems(
                'p1/subjects/$id/episodes',
                SubjectEpisode.fromJson,
                100,
              )
              : const [],
      previews: const [],
      comments:
          section == 'comments'
              ? await _fetchItems(
                'p1/subjects/$id/comments',
                SubjectComment.fromJson,
                40,
              )
              : const [],
      characters:
          section == 'characters'
              ? await _fetchItems(
                'p1/subjects/$id/characters',
                SubjectCharacter.fromJson,
                100,
              )
              : const [],
      staffs:
          section == 'staffs'
              ? await _fetchItems(
                'p1/subjects/$id/staffs/persons',
                SubjectStaff.fromJson,
                100,
              )
              : const [],
      relations:
          section == 'relations'
              ? await _fetchItems(
                'p1/subjects/$id/relations',
                SubjectRelation.fromJson,
                100,
              )
              : const [],
      indexes:
          section == 'indexes'
              ? await _fetchItems(
                'p1/subjects/$id/indexes',
                SubjectIndex.fromJson,
                40,
              )
              : const [],
      reviews:
          section == 'reviews'
              ? await _fetchItems(
                'p1/subjects/$id/reviews',
                SubjectReview.fromJson,
                20,
              )
              : const [],
      topics:
          section == 'topics'
              ? await _fetchItems(
                'p1/subjects/$id/topics',
                SubjectTopic.fromJson,
                40,
              )
              : const [],
    );
  }

  @override
  Future<UserProfileData> fetchUserBase(String username) async =>
      UserProfileData(
        user: await users.fetchUser(username),
        timeline: const [],
        collections: const [],
        characters: const [],
        persons: const [],
        blogs: const [],
        indexes: const [],
        friends: const [],
      );

  @override
  Future<UserProfileData> fetchUserSection(
    String username,
    String section,
  ) async {
    final base = await fetchUserBase(username);
    final path = 'p1/users/${Uri.encodeComponent(username)}';
    final recent = section == 'recent';
    return UserProfileData(
      user: base.user,
      timeline:
          section == 'timeline' || recent
              ? _items(
                    await _api.get(
                      '$path/timeline',
                      query: {'limit': recent ? '6' : '20'},
                    ),
                  )
                  .map(
                    (item) => TimelineEntry.fromJson({
                      ...item,
                      if (item['user'] == null)
                        'user': {
                          'id': base.user.id,
                          'username': username,
                          'nickname': base.user.nickname,
                          'avatar': base.user.avatarUrl,
                        },
                    }),
                  )
                  .toList()
              : const [],
      collections:
          recent
              ? _items(
                await _api.get(
                  '$path/collections/subjects',
                  query: {'limit': '12'},
                ),
              ).map(UserContentItem.fromSubject).toList()
              : const [],
      characters:
          section == 'people'
              ? _items(
                await _api.get(
                  '$path/collections/characters',
                  query: {'limit': '40'},
                ),
              ).map(UserContentItem.fromMono).toList()
              : const [],
      persons:
          section == 'people'
              ? _items(
                await _api.get(
                  '$path/collections/persons',
                  query: {'limit': '40'},
                ),
              ).map(UserContentItem.fromMono).toList()
              : const [],
      blogs:
          section == 'blogs'
              ? _items(
                await _api.get('$path/blogs', query: {'limit': '30'}),
              ).map(UserContentItem.fromBlog).toList()
              : const [],
      indexes:
          section == 'indexes'
              ? _items(
                await _api.get('$path/indexes', query: {'limit': '30'}),
              ).map(UserContentItem.fromIndex).toList()
              : const [],
      friends:
          section == 'friends'
              ? _items(
                await _api.get('$path/friends', query: {'limit': '50'}),
              ).map(CommunityUser.fromJson).toList()
              : const [],
    );
  }

  @override
  Future<List<Subject>> fetchTrending({int type = 2, int limit = 20}) async {
    final json = await _api.get(
      'p1/trending/subjects',
      query: {'type': '$type', 'offset': '0', 'limit': '$limit'},
    );
    return _subjectPage(json);
  }

  @override
  Future<List<Subject>> fetchSubjects({
    required int type,
    required String sort,
    int page = 1,
  }) async {
    return (await fetchSubjectPage(type: type, sort: sort, page: page)).items;
  }

  @override
  Future<Paged<Subject>> fetchSubjectPage({
    required int type,
    required String sort,
    int page = 1,
  }) async {
    final json = await _api.get(
      'p1/subjects',
      query: {'type': '$type', 'sort': sort, 'page': '$page'},
    );
    return _pagedSubjects(
      json,
      fallbackOffset: (page - 1) * 20,
      fallbackLimit: 20,
    );
  }

  @override
  Future<List<Subject>> searchSubjects(String keyword, {int? type}) async {
    return (await searchSubjectPage(keyword, type: type)).items;
  }

  @override
  Future<Paged<Subject>> searchSubjectPage(
    String keyword, {
    int? type,
    int offset = 0,
  }) async {
    final key = '$currentUsername:$type:${keyword.trim()}:$offset';
    final hit = _searchCache[key];
    if (hit != null &&
        DateTime.now().difference(hit.at) < const Duration(minutes: 2)) {
      return hit.request;
    }
    final request = _searchSubjectPage(keyword.trim(), type, offset);
    if (_searchCache.length >= 40) _searchCache.remove(_searchCache.keys.first);
    _searchCache[key] = (at: DateTime.now(), request: request);
    try {
      return await request;
    } on Object {
      if (identical(_searchCache[key]?.request, request)) {
        _searchCache.remove(key);
      }
      rethrow;
    }
  }

  @override
  Future<Paged<PersonEntry>> searchPersons(
    String keyword, {
    required int offset,
  }) => _searchPeople('persons', keyword, offset, PersonEntry.fromJson);

  @override
  Future<Paged<CharacterEntry>> searchCharacters(
    String keyword, {
    required int offset,
  }) => _searchPeople('characters', keyword, offset, CharacterEntry.fromJson);

  Future<Paged<T>> _searchPeople<T>(
    String endpoint,
    String keyword,
    int offset,
    T Function(Map<String, dynamic>) parse,
  ) async {
    const limit = 30;
    final json = await _api.post(
      'p1/search/$endpoint',
      readOnly: true,
      query: {'offset': '$offset', 'limit': '$limit'},
      body: {'keyword': keyword, 'filter': <String, dynamic>{}},
    );
    if (json is! Map || json['data'] is! List) {
      throw const ApiException('responseInvalid');
    }
    return Paged(
      items: _items(json).map(parse).toList(),
      offset: (json['offset'] as num?)?.toInt() ?? offset,
      limit: (json['limit'] as num?)?.toInt() ?? limit,
      total: (json['total'] as num?)?.toInt(),
    );
  }

  Future<Paged<Subject>> _searchSubjectPage(
    String keyword,
    int? type,
    int offset,
  ) async {
    final filter = <String, dynamic>{'nsfw': true};
    if (type != null && type > 0) filter['type'] = [type];
    final json = await _api.post(
      'p1/search/subjects',
      readOnly: true,
      query: {'offset': '$offset', 'limit': '30'},
      body: {'keyword': keyword, 'filter': filter, 'sort': 'match'},
    );
    return _pagedSubjects(json, fallbackOffset: offset, fallbackLimit: 30);
  }

  @override
  Future<Subject> fetchSubject(int id) async {
    return Subject.fromJson(await _fetchSubjectJson(id));
  }

  @override
  Future<Paged<Subject>> tagPage(ComposeTagQuery query, int page) async {
    if (!const {1, 2, 3, 4, 6}.contains(query.type) ||
        query.tag.trim().isEmpty ||
        query.tag.length > 200 ||
        page < 1 ||
        !const {'subject', 'meta'}.contains(query.category) ||
        !const {'rank', 'date', 'collects'}.contains(query.sort)) {
      throw const ApiException('fieldInvalid');
    }
    final raw = await _api.get(
      'p1/subjects',
      query: {
        'type': '${query.type}',
        'sort': query.sort,
        'page': '$page',
        'tags': query.tag,
        'tagsCat': query.category,
      },
    );
    if (raw is! Map ||
        raw['data'] is! List ||
        raw['total'] is! num ||
        (raw['total'] as num) < 0) {
      throw const ApiException('responseInvalid');
    }
    final items = _items(raw).map(Subject.fromJson).toList();
    // 私有接口的 total 表示总页数，使用页单位保留末页语义。
    return Paged<Subject>(
      items: items,
      offset: page - 1,
      limit: 1,
      total: null,
      hasMoreOverride: page < ((raw['total'] as num?)?.toInt() ?? page),
    );
  }

  @override
  Future<ComposeBlogDetail> fetchBlog(int id) async {
    if (id <= 0) throw const ApiException('fieldInvalid');
    final blog = ComposeBlog.fromJson(_map(await _api.get('p1/blogs/$id')));
    final errors = <String, Object>{};
    Future<List<T>> section<T>(
      String name,
      T Function(Map<String, dynamic>) parse,
    ) async {
      try {
        final raw = await _api.get('p1/blogs/$id/$name');
        if (raw is! List) throw const ApiException('responseInvalid');
        return _items(raw).map(parse).toList();
      } on Object catch (error) {
        errors[name] = error;
        return [];
      }
    }

    final subjects = section('subjects', Subject.fromJson);
    final comments = section('comments', CommunityReply.fromJson);
    Future<Paged<ComposeBlogPhoto>?> loadPhotos() async {
      try {
        return await fetchBlogPhotos(id);
      } on Object catch (error) {
        errors['photos'] = error;
        return null;
      }
    }

    final photos = loadPhotos();
    final photoPage = await photos;
    return ComposeBlogDetail(
      blog,
      await subjects,
      await comments,
      photos: photoPage?.items ?? const [],
      photoTotal: photoPage?.total ?? 0,
      errors: errors,
    );
  }

  @override
  void invalidateBlogComments(int id) =>
      _api.invalidateResources({'p1/blogs/$id/comments'});

  @override
  Future<void> createBlogComment(
    int id,
    String content, {
    required SessionScope scope,
    int replyTo = 0,
  }) async {
    if (scope != _api.sessionScope || id <= 0 || content.trim().isEmpty) {
      throw const ApiException('commentSessionChanged');
    }
    final page = await _api.siteDocument('/blog/$id', scope: scope);
    final form = html.parse(page.html).querySelector('#ReplyForm');
    final action = form?.attributes['action'] ?? '';
    if (Uri.parse('https://bgm.tv/blog/$id').resolve(action).path !=
        '/blog/entry/$id/new_reply') {
      throw const ApiException('responseInvalid');
    }
    final hash =
        form?.querySelector('input[name="formhash"]')?.attributes['value'] ??
        '';
    if (hash.isEmpty) throw const ApiException('profileWebLoginRequired');
    if (scope != _api.sessionScope) {
      throw const ApiException('commentSessionChanged');
    }
    final response = await _api.postWebForm(
      'blog/entry/$id/new_reply?ajax=1',
      referer: 'https://bgm.tv/blog/$id',
      fields: {
        'formhash': hash,
        'lastview': '',
        'content': content.trim(),
        'submit': 'submit',
        if (replyTo > 0) 'related': '$replyTo',
      },
    );
    _requireReplyConfirmation(response);
    invalidateBlogComments(id);
    if (scope != _api.sessionScope) {
      throw const ApiException('commentSessionChanged', outcomeUnknown: true);
    }
  }

  @override
  Future<Map<String, dynamic>> indexInfo(int id) async =>
      _map(await _api.get('p1/indexes/$id'));
  @override
  Future<Paged<Map<String, dynamic>>> indexEntries(
    int id, {
    int offset = 0,
  }) async {
    final raw = await _api.get(
      'p1/indexes/$id/related',
      query: {'limit': '30', 'offset': '$offset'},
    );
    if (raw is! Map || raw['data'] is! List || raw['total'] is! num) {
      throw const ApiException('responseInvalid');
    }
    final items = _items(raw);
    final total = (raw['total'] as num).toInt();
    if (items.isEmpty && offset < total) {
      throw const ApiException('responseInvalid');
    }
    return Paged(items: items, offset: offset, limit: 30, total: total);
  }

  @override
  Future<Paged<ComposeBlogPhoto>> fetchBlogPhotos(
    int id, {
    int offset = 0,
  }) async {
    if (id <= 0 || offset < 0) throw const ApiException('fieldInvalid');
    final raw = await _api.get(
      'p1/blogs/$id/photos',
      query: {'limit': '100', 'offset': '$offset'},
    );
    if (raw is! Map ||
        raw['data'] is! List ||
        raw['total'] is! num ||
        (raw['total'] as num) < 0) {
      throw const ApiException('responseInvalid');
    }
    final items = _items(raw).map(ComposeBlogPhoto.fromJson).toList();
    final total = (raw['total'] as num).toInt();
    if ((items.isEmpty && offset < total) ||
        items.map((photo) => photo.id).toSet().length != items.length) {
      throw const ApiException('responseInvalid');
    }
    return Paged(items: items, offset: offset, limit: 100, total: total);
  }

  @override
  Future<SubjectDetailData> fetchSubjectDetails(int id) async {
    final subjectJson = await _fetchSubjectJson(id);
    final errors = <String, String>{};
    final sections = <(String, Future<List<Object>> Function())>[
      (
        'episodes',
        () => _fetchItems(
          'p1/subjects/$id/episodes',
          SubjectEpisode.fromJson,
          100,
        ),
      ),
      ('previews', () async => const []),
      (
        'comments',
        () => _fetchItems(
          'p1/subjects/$id/comments',
          SubjectComment.fromJson,
          40,
        ),
      ),
      (
        'characters',
        () => _fetchItems(
          'p1/subjects/$id/characters',
          SubjectCharacter.fromJson,
          100,
        ),
      ),
      (
        'staffs',
        () => _fetchItems(
          'p1/subjects/$id/staffs/persons',
          SubjectStaff.fromJson,
          100,
        ),
      ),
      (
        'relations',
        () => _fetchItems(
          'p1/subjects/$id/relations',
          SubjectRelation.fromJson,
          100,
        ),
      ),
      (
        'indexes',
        () => _fetchItems('p1/subjects/$id/indexes', SubjectIndex.fromJson, 40),
      ),
      (
        'reviews',
        () =>
            _fetchItems('p1/subjects/$id/reviews', SubjectReview.fromJson, 20),
      ),
      (
        'topics',
        () => _fetchItems('p1/subjects/$id/topics', SubjectTopic.fromJson, 40),
      ),
    ];
    final results = await Future.wait(
      sections.map(
        (section) =>
            _safeItems(section.$2(), errors: errors, section: section.$1),
      ),
    );

    return SubjectDetailData.fromSubjectJson(
      json: subjectJson,
      sectionErrors: Map.unmodifiable(errors),
      episodes: results[0].cast<SubjectEpisode>(),
      previews: results[1].cast<SubjectPreview>(),
      comments: results[2].cast<SubjectComment>(),
      characters: results[3].cast<SubjectCharacter>(),
      staffs: results[4].cast<SubjectStaff>(),
      relations: results[5].cast<SubjectRelation>(),
      indexes: results[6].cast<SubjectIndex>(),
      reviews: results[7].cast<SubjectReview>(),
      topics: results[8].cast<SubjectTopic>(),
    );
  }

  @override
  Future<List<TimelineEntry>> fetchTimeline({
    String mode = 'all',
    int? category,
  }) async {
    final query = <String, String>{'mode': mode, 'limit': '20'};
    final json = await _api.get('p1/timeline', query: query);
    if (json is! List) throw const ApiException('时间线数据格式不正确');
    return json
        .whereType<Map>()
        .map((item) => TimelineEntry.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => category == null || item.category == category)
        .toList();
  }

  @override
  Future<List<Topic>> fetchTopics({String type = 'all'}) async {
    final json = await _api.get(
      'p1/rakuen/topics',
      query: {'type': type, 'limit': '60'},
    );
    final data = json is Map ? json['data'] ?? json['result'] : json;
    if (data is! List) throw const ApiException('超展开数据格式不正确');
    return data
        .whereType<Map>()
        .map((item) => Topic.fromJson(Map<String, dynamic>.from(item)))
        .where((topic) => topic.title.isNotEmpty)
        .toList();
  }

  @override
  Future<TopicDetailData> fetchTopicDetails(Topic topic) async {
    if (topic.type != 'group' && topic.type != 'subject') {
      throw const ApiException('该类型没有讨论详情接口');
    }
    final owner = topic.type == 'group' ? 'groups' : 'subjects';
    final json = await _api.get('p1/$owner/-/topics/${topic.id}');
    if (json is! Map) throw const ApiException('讨论详情数据格式不正确');
    return TopicDetailData.fromJson(
      Map<String, dynamic>.from(json),
      type: topic.type,
    );
  }

  @override
  Future<void> createTopicReply(Topic topic, String content) async {
    final value = content.trim();
    if (value.isEmpty) throw const ApiException('评论内容不能为空');
    if (topic.type != 'group' && topic.type != 'subject') {
      throw const ApiException('该类型暂不支持发表评论');
    }
    final formHash = _api.formHash;
    if (!_api.isLoggedIn || formHash.isEmpty) {
      throw const ApiException('请先登录后再发表评论');
    }
    final owner = topic.type == 'group' ? 'group' : 'subject';
    final json = await _api.postWebForm(
      '$owner/topic/${topic.id}/new_reply?ajax=1',
      referer: 'https://bgm.tv/$owner/topic/${topic.id}',
      fields: {
        'lastview': '',
        'formhash': formHash,
        'content': value,
        'submit': 'submit',
      },
    );
    _requireReplyConfirmation(json);
    _api.invalidateResources({
      'p1/${owner}s/-/topics/${topic.id}',
      'p1/rakuen/topics',
    });
  }

  @override
  Future<UserProfileData> fetchUserProfile(String username) async {
    final errors = <String, String>{};
    final encoded = Uri.encodeComponent(username);
    final results = await Future.wait<dynamic>([
      users.fetchUser(username),
      _safeJson(
        _api.get('p1/users/$encoded/timeline', query: {'limit': '20'}),
        const [],
        errors: errors,
        section: 'timeline',
      ),
      _safeJson(
        _api.get(
          'p1/users/$encoded/collections/subjects',
          query: {'limit': '100'},
        ),
        const {},
        errors: errors,
        section: 'collections',
      ),
      _safeJson(
        _api.get(
          'p1/users/$encoded/collections/characters',
          query: {'limit': '40'},
        ),
        const {},
        errors: errors,
        section: 'characters',
      ),
      _safeJson(
        _api.get(
          'p1/users/$encoded/collections/persons',
          query: {'limit': '40'},
        ),
        const {},
        errors: errors,
        section: 'persons',
      ),
      _safeJson(
        _api.get('p1/users/$encoded/blogs', query: {'limit': '30'}),
        const {},
        errors: errors,
        section: 'blogs',
      ),
      _safeJson(
        _api.get('p1/users/$encoded/indexes', query: {'limit': '30'}),
        const {},
        errors: errors,
        section: 'indexes',
      ),
      _safeJson(
        _api.get('p1/users/$encoded/friends', query: {'limit': '50'}),
        const {},
        errors: errors,
        section: 'friends',
      ),
    ]);
    final user = results[0] as CommunityUser;
    return UserProfileData(
      sectionErrors: Map.unmodifiable(errors),
      user: user,
      timeline:
          _items(results[1])
              .map(
                (item) => TimelineEntry.fromJson({
                  ...item,
                  if (item['user'] == null)
                    'user': {
                      'id': user.id,
                      'username': user.username,
                      'nickname': user.nickname,
                      'avatar': user.avatarUrl,
                    },
                }),
              )
              .toList(),
      collections: _items(results[2]).map(UserContentItem.fromSubject).toList(),
      characters: _items(results[3]).map(UserContentItem.fromMono).toList(),
      persons: _items(results[4]).map(UserContentItem.fromMono).toList(),
      blogs: _items(results[5]).map(UserContentItem.fromBlog).toList(),
      indexes: _items(results[6]).map(UserContentItem.fromIndex).toList(),
      friends: _items(results[7]).map(CommunityUser.fromJson).toList(),
    );
  }

  @override
  Future<CharacterDetailData> fetchCharacterDetails(int id) async {
    final errors = <String, String>{};
    final results = await Future.wait<dynamic>([
      _api.get('p1/characters/$id'),
      _safeJson(
        _api.get('p1/characters/$id/casts', query: {'limit': '100'}),
        const {},
        errors: errors,
        section: 'works',
      ),
      _safeJson(
        _api.get('p1/characters/$id/collects', query: {'limit': '50'}),
        const {},
        errors: errors,
        section: 'collectors',
      ),
      _safeJson(
        _api.get('p1/characters/$id/comments'),
        const [],
        errors: errors,
        section: 'comments',
      ),
      _safeJson(
        _api.get('p1/characters/$id/indexes', query: {'limit': '40'}),
        const {},
        errors: errors,
        section: 'indexes',
      ),
    ]);
    if (results.first is! Map) throw const ApiException('角色资料格式不正确');
    return CharacterDetailData(
      sectionErrors: Map.unmodifiable(errors),
      character: CharacterEntry.fromJson(
        Map<String, dynamic>.from(results[0] as Map),
      ),
      works: _items(results[1]).map(CharacterWork.fromJson).toList(),
      collectors:
          _items(
            results[2],
          ).map((item) => CommunityUser.fromJson(_map(item['user']))).toList(),
      comments: _items(results[3]).map(CommunityReply.fromJson).toList(),
      indexes: _items(results[4]).map(UserContentItem.fromIndex).toList(),
    );
  }

  @override
  Future<List<CommunityReply>> fetchEpisodeComments(int episodeId) async {
    final json = await _api.get('p1/episodes/$episodeId/comments');
    return _items(json)
        .map(CommunityReply.fromJson)
        .where(
          (item) =>
              item.content.isNotEmpty ||
              item.replies.isNotEmpty ||
              !item.isVisible,
        )
        .toList();
  }

  @override
  Future<void> createEpisodeComment(int episodeId, String content) async {
    final value = content.trim();
    if (value.isEmpty) throw const ApiException('评论内容不能为空');
    final formHash = _api.formHash;
    if (!_api.isLoggedIn || formHash.isEmpty) {
      throw const ApiException('请先登录后再发表评论');
    }
    final json = await _api.postWebForm(
      'subject/ep/$episodeId/new_reply?ajax=1',
      referer: 'https://bgm.tv/ep/$episodeId',
      fields: {
        'lastview': '',
        'formhash': formHash,
        'content': value,
        'submit': 'submit',
      },
    );
    _requireReplyConfirmation(json);
    _api.invalidateResources({'p1/episodes/$episodeId/comments'});
  }

  @override
  Future<void> createNestedComment({
    required int resourceId,
    Topic? topic,
    required CommunityReply root,
    required CommunityReply replyTo,
    required String content,
  }) async {
    final scope = _api.sessionScope;
    final rootUser = root.user.id > 0 ? root.user.id : root.creatorId;
    final replyUser = replyTo.user.id > 0 ? replyTo.user.id : replyTo.creatorId;
    if (!_api.isLoggedIn || _api.formHash.isEmpty) {
      throw const ApiException('loginRequired');
    }
    if (resourceId <= 0 ||
        root.id <= 0 ||
        replyUser <= 0 ||
        rootUser <= 0 ||
        !root.isVisible ||
        !replyTo.isVisible ||
        content.trim().isEmpty) {
      throw const ApiException('commentInvalid');
    }
    if (topic != null && topic.type != 'group' && topic.type != 'subject') {
      throw const ApiException('commentInvalid');
    }
    final owner = topic == null ? 'subject/ep' : '${topic.type}/topic';
    final json = await _api.postWebForm(
      '$owner/$resourceId/new_reply?ajax=1',
      referer:
          topic == null
              ? 'https://bgm.tv/ep/$resourceId'
              : 'https://bgm.tv/$owner/$resourceId',
      fields: {
        'formhash': _api.formHash,
        'content': content.trim(),
        'related': '${root.id}',
        'sub_reply_uid': '$replyUser',
        'post_uid': '$rootUser',
        'related_photo': '0',
        'lastview': '',
        'submit': 'submit',
      },
    );
    _requireReplyConfirmation(json);
    if (scope != _api.sessionScope) {
      throw const ApiException('commentSessionChanged', outcomeUnknown: true);
    }
    invalidateCommentReads(
      episodeId: topic == null ? resourceId : null,
      topic: topic,
    );
  }

  @override
  Future<List<CommunityReply>> fetchPersonComments(int personId) async {
    final json = await _api.get('p1/persons/$personId/comments');
    return _items(json)
        .map(CommunityReply.fromJson)
        .where((item) => item.content.isNotEmpty)
        .toList();
  }

  @override
  Future<void> updateSubjectCollection(
    int subjectId, {
    required int type,
    required int rate,
    required String comment,
    required bool isPrivate,
    bool wasCollected = true,
  }) async {
    await saveCollection(
      subjectId,
      CollectionPatch(
        type: type,
        rate: rate,
        comment: comment,
        isPrivate: isPrivate,
      ),
    );
  }

  @override
  Future<void> updateEpisodeProgress(
    int episodeId,
    int type, {
    bool batch = false,
  }) async {
    final session = _api.sessionScope;
    final episode = await fetchEpisode(episodeId);
    if (session != _api.sessionScope) {
      throw const ApiException('commentSessionChanged');
    }
    await episodeProgress.save(
      episode.subjectId,
      episodeId,
      type,
      session: session,
      batch: batch,
    );
  }

  @override
  Future<SubjectEpisode> fetchEpisode(int id) async {
    if (id <= 0) throw const ApiException('fieldInvalid');
    final raw = await _api.get('p1/episodes/$id');
    if (raw is! Map) throw const ApiException('fieldInvalid');
    return SubjectEpisode.fromJson(Map<String, dynamic>.from(raw));
  }

  @override
  Future<void> toggleCharacterCollection(
    int characterId,
    bool collected,
  ) async {
    if (collected) {
      await _api.delete(
        'p1/collections/characters/$characterId',
        body: const {},
      );
    } else {
      await _api.put('p1/collections/characters/$characterId', body: const {});
    }
    _collectionChanges.value++;
  }

  @override
  Future<PersonDetailData> fetchPersonDetails(int id) async {
    final errors = <String, String>{};
    final results = await Future.wait<dynamic>([
      _api.get('p1/persons/$id'),
      _safeJson(
        _api.get('p1/persons/$id/comments'),
        const [],
        errors: errors,
        section: 'comments',
      ),
    ]);
    if (results.first is! Map) throw const ApiException('制作人员资料格式不正确');
    return PersonDetailData(
      sectionErrors: Map.unmodifiable(errors),
      person: PersonEntry.fromJson(
        Map<String, dynamic>.from(results.first as Map),
      ),
      comments: _items(results[1]).map(CommunityReply.fromJson).toList(),
    );
  }

  @override
  Future<void> toggleFriend(String username, bool isFriend) {
    final encoded = Uri.encodeComponent(username);
    return isFriend
        ? _api.delete('p1/friends/$encoded')
        : _api.put('p1/friends/$encoded');
  }

  @override
  Future<void> setEpisodeCommentReaction(int commentId, String? value) =>
      _setReaction('p1/episodes/-/comments/$commentId/like', value);

  @override
  Future<void> setSubjectCommentReaction(int commentId, String? value) =>
      _setReaction('p1/subjects/-/collects/$commentId/like', value);

  @override
  Future<void> setTopicPostReaction(
    String topicType,
    int postId,
    String? value,
  ) {
    if (topicType != 'group' && topicType != 'subject') {
      throw const ApiException('该类型不支持贴贴');
    }
    final owner = topicType == 'group' ? 'groups' : 'subjects';
    final path = 'p1/$owner/-/posts/$postId/like';
    return _setReaction(path, value);
  }

  @override
  Future<void> setTimelineReaction(int timelineId, String? value) =>
      _setReaction('p1/timeline/$timelineId/like', value);

  Future<void> _setReaction(String path, String? value) async {
    if (value == null) {
      await _api.delete(path);
      return;
    }
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0 || parsed.toString() != value) {
      throw const ApiException('无效的贴贴编号');
    }
    await _api.put(path, body: {'value': parsed});
  }

  List<Subject> _subjectPage(dynamic json) {
    final data = json is Map ? json['data'] ?? json['result'] : json;
    if (data is! List) throw const ApiException('条目列表数据格式不正确');
    return data.map(_subjectFromWrapper).where((item) => item.id > 0).toList();
  }

  Paged<Subject> _pagedSubjects(
    dynamic json, {
    required int fallbackOffset,
    required int fallbackLimit,
  }) {
    final map = json is Map ? json : const {};
    return Paged(
      items: _subjectPage(json),
      offset: (map['offset'] as num?)?.toInt() ?? fallbackOffset,
      limit: (map['limit'] as num?)?.toInt() ?? fallbackLimit,
      total: (map['total'] as num?)?.toInt(),
    );
  }

  Subject _subjectFromWrapper(dynamic value) {
    if (value is! Map) return const Subject(id: 0, title: '');
    final map = Map<String, dynamic>.from(value);
    final nested = map['subject'];
    if (nested is Map) {
      return Subject.fromJson(Map<String, dynamic>.from(nested));
    }
    return Subject.fromJson(map);
  }

  Future<Map<String, dynamic>> _fetchSubjectJson(int id) async {
    final json = await _api.get('p1/subjects/$id');
    if (json is! Map) throw const ApiException('条目数据格式不正确');
    return Map<String, dynamic>.from(json);
  }

  Future<List<T>> _fetchItems<T>(
    String path,
    T Function(Map<String, dynamic>) parser,
    int limit,
  ) async {
    final json = await _api.get(path, query: {'limit': '$limit'});
    final data = json is Map ? json['data'] ?? json['result'] : json;
    if (data is! List) throw const ApiException('区块列表数据格式不正确');
    return data
        .whereType<Map>()
        .map((item) => parser(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<Object>> _safeItems<T>(
    Future<List<T>> request, {
    Map<String, String>? errors,
    String? section,
  }) async {
    try {
      return (await request).cast<Object>();
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 429) rethrow;
      debugPrint('可选区块加载失败：${error.message}');
      if (errors != null && section != null) errors[section] = '$error';
      return const [];
    } on Object catch (error) {
      debugPrint('可选区块解析失败：${error.runtimeType}');
      if (errors != null && section != null) errors[section] = '数据解析失败，请稍后重试';
      return const [];
    }
  }

  /// 只接受站点明确的发布确认，未知响应不能作为成功。
  void _requireReplyConfirmation(dynamic json) {
    if (json is Map && json['status'] == 'error') {
      throw ApiException('${json['msg'] ?? json['message'] ?? '评论发布失败'}');
    }
    if (json is! Map || !(json['status'] == 'ok' || json['posts'] is Map)) {
      throw const ApiException('未收到评论发布确认，请刷新确认后再试', outcomeUnknown: true);
    }
  }

  Future<dynamic> _safeJson(
    Future<dynamic> request,
    dynamic fallback, {
    Map<String, String>? errors,
    String? section,
  }) async {
    try {
      final result = await request;
      final items = result is Map ? result['data'] ?? result['result'] : result;
      if (items is! List) throw const ApiException('区块列表数据格式不正确');
      return result;
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 429) rethrow;
      debugPrint('可选区块加载失败：${error.message}');
      if (errors != null && section != null) errors[section] = '$error';
      return fallback;
    } on Object catch (error) {
      debugPrint('可选区块解析失败：${error.runtimeType}');
      if (errors != null && section != null) errors[section] = '数据解析失败，请稍后重试';
      return fallback;
    }
  }

  List<Map<String, dynamic>> _items(dynamic json) {
    final data = json is Map ? json['data'] ?? json['result'] : json;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    unawaited(_collectionSubscription.cancel());
    unawaited(_coordinator.close());
    collections.close();
    users.close();
    previewService.dispose();
    _collectionChanges.dispose();
    _api.close();
  }
}
