import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/community_models.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models.dart';
import '../../core/paged.dart';
import '../../core/paged_controller.dart';
import '../../data/bangumi_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_footer.dart';
import '../../widgets/subject_card.dart';
import '../character/character_detail_page.dart';
import '../person/person_detail_page.dart';
import '../subject/subject_navigation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/network/app_image_cache.dart';

Future<void> showSubjectSearch({
  required BuildContext context,
  required BangumiRepository repository,
  int? type,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => SubjectSearchPage(repository: repository, type: type),
  ),
);

enum _SearchCategory { works, persons, characters }

class SubjectSearchPage extends StatefulWidget {
  const SubjectSearchPage({super.key, required this.repository, this.type});

  final BangumiRepository repository;
  final int? type;

  @override
  State<SubjectSearchPage> createState() => _SubjectSearchPageState();
}

class _SubjectSearchPageState extends State<SubjectSearchPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _activeQuery = '';
  _SearchCategory _category = _SearchCategory.works;
  bool _waiting = false;

  late final _results = PagedController<Object>(
    load: _load,
    idOf:
        (item) => switch (item) {
          Subject(:final id) => id,
          PersonEntry(:final id) => id,
          CharacterEntry(:final id) => id,
          _ => throw StateError('Unsupported search result'),
        },
  );

  Future<Paged<Object>> _load(int offset) {
    final repo = widget.repository;
    return switch (_category) {
      _SearchCategory.persons => (repo as PeopleSearchRepository).searchPersons(
        _activeQuery,
        offset: offset,
      ),
      _SearchCategory.characters => (repo as PeopleSearchRepository)
          .searchCharacters(_activeQuery, offset: offset),
      _SearchCategory.works => searchPage(
        repo,
        _activeQuery,
        type: widget.type,
        offset: offset,
      ),
    };
  }

  void _search({bool immediate = false, bool categoryChanged = false}) {
    _debounce?.cancel();
    final query = _text.text.trim();
    if (query.isEmpty) {
      setState(() {
        _waiting = false;
        _activeQuery = '';
      });
      return;
    }
    if (query == _activeQuery && !categoryChanged) {
      setState(() => _waiting = false);
      return;
    }
    void execute() {
      setState(() {
        _activeQuery = query;
        _waiting = false;
      });
      _results.reset();
    }

    if (immediate) {
      execute();
    } else {
      setState(() => _waiting = true);
      _debounce = Timer(const Duration(milliseconds: 350), execute);
    }
  }

  void _retry() {
    if (_results.error != null) invalidateRepositoryCache(widget.repository);
    _results.loadMore();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    _results.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final categories = [
      _SearchCategory.works,
      if (widget.type == null &&
          widget.repository is PeopleSearchRepository) ...[
        _SearchCategory.persons,
        _SearchCategory.characters,
      ],
    ];
    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: ContentFrame(
          maxWidth: 760,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(2, 6, 16, 8),
                child: Row(
                  children: [
                    const BackButton(),
                    const SizedBox(width: 2),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('search-query'),
                        controller: _text,
                        focusNode: _focus,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => _search(),
                        onSubmitted: (_) => _search(immediate: true),
                        decoration: InputDecoration(
                          hintText: strings.t('searchHint'),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 21,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 44,
                          ),
                          suffixIcon:
                              _text.text.isEmpty
                                  ? null
                                  : IconButton(
                                    tooltip: strings.t('clear'),
                                    onPressed: () {
                                      _text.clear();
                                      _search();
                                      _focus.requestFocus();
                                    },
                                    icon: const Icon(Icons.cancel, size: 18),
                                  ),
                          filled: true,
                          fillColor: colors.onSurface.withValues(alpha: .07),
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(30)),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(30)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: _results,
                  builder: (context, _) {
                    final idle = _text.text.trim().isEmpty;
                    final total = idle || _waiting ? null : _results.total;
                    return Column(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final category in categories)
                                _SearchTab(
                                  label: strings.t(
                                    'searchCategory_${category.name}',
                                  ),
                                  selected: _category == category,
                                  count: _category == category ? total : null,
                                  onTap: () {
                                    if (_category == category) return;
                                    setState(() => _category = category);
                                    _search(
                                      immediate: true,
                                      categoryChanged: true,
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(child: _body(strings, idle)),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations strings, bool idle) {
    if (idle) {
      return EmptyView(
        message: strings.t('searchStart'),
        icon: Icons.search_rounded,
      );
    }
    if (_waiting || (_results.loading && _results.items.isEmpty)) {
      return const LoadingView();
    }
    if (_results.error != null && _results.items.isEmpty) {
      return NetworkErrorView(error: _results.error!, onRetry: _retry);
    }
    final items = _results.items;
    if (items.isEmpty) {
      return EmptyView(
        message: strings.t('searchEmpty'),
        icon: Icons.search_off_rounded,
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            notification.metrics.extentAfter < 280 &&
            _results.error == null) {
          _results.loadMore();
        }
        return false;
      },
      child: ListView.separated(
        key: ValueKey((_activeQuery, _category)),
        padding: const EdgeInsets.fromLTRB(12, 6, 14, 20),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: items.length + 1,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 86),
        itemBuilder:
            (context, index) =>
                index == items.length
                    ? PagedFooter(
                      loading: _results.loading,
                      hasMore: _results.hasMore,
                      error: _results.error,
                      onLoadMore: _retry,
                    )
                    : _resultItem(context, items[index]),
      ),
    );
  }

  Widget _resultItem(BuildContext context, Object item) {
    void openPerson(int id, {required bool character}) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) =>
                  character
                      ? CharacterDetailPage(
                        characterId: id,
                        repository: widget.repository,
                      )
                      : PersonDetailPage(
                        personId: id,
                        repository: widget.repository,
                      ),
        ),
      );
    }

    return switch (item) {
      Subject() => _SearchRow(
        title: item.title,
        description:
            item.subtitle.isNotEmpty
                ? item.subtitle
                : [
                  item.typeLabel,
                  item.airDate,
                ].where((value) => value.isNotEmpty).join(' · '),
        tags:
            item.calendarTags.isNotEmpty
                ? item.calendarTags
                : item.originalTitle == item.title
                ? ''
                : item.originalTitle,
        artwork: PosterArt(subject: item, cacheWidth: 250),
        score: item.score,
        ratings: item.ratingCount,
        onTap:
            () => openSubjectDetails(
              context,
              subject: item,
              repository: widget.repository,
              heroTag: 'search-${item.id}',
            ),
      ),
      PersonEntry() => _SearchRow(
        title: item.name,
        description: item.originalName == item.name ? '' : item.originalName,
        tags: item.info,
        artwork: _PeopleArt(url: item.imageUrl),
        onTap: () => openPerson(item.id, character: false),
      ),
      CharacterEntry() => _SearchRow(
        title: item.name,
        description: item.originalName == item.name ? '' : item.originalName,
        tags: item.info,
        artwork: _PeopleArt(url: item.imageUrl),
        onTap: () => openPerson(item.id, character: true),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _SearchTab extends StatelessWidget {
  const _SearchTab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text =
        count == null
            ? label
            : '$label (${MaterialLocalizations.of(context).formatDecimal(count!)})';
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color:
                    selected ? theme.colorScheme.primary : Colors.transparent,
              ),
            ),
          ),
          child: Text(
            text,
            style: theme.textTheme.labelLarge?.copyWith(
              color:
                  selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.title,
    required this.description,
    required this.tags,
    required this.artwork,
    required this.onTap,
    this.score = 0,
    this.ratings = 0,
  });

  final String title, description, tags;
  final Widget artwork;
  final VoidCallback onTap;
  final double score;
  final int ratings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metadata = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 74,
              height: 80,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: artwork,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: metadata,
                      ),
                    ),
                  if (tags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        tags,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: metadata,
                      ),
                    ),
                ],
              ),
            ),
            if (score > 0) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).width.clamp(0, 430) * .27,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '★ ${score.toStringAsFixed(1)}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    if (ratings > 0)
                      Text(
                        AppLocalizations.of(context)
                            .t('searchRatingCount')
                            .replaceFirst(
                              '{count}',
                              MaterialLocalizations.of(
                                context,
                              ).formatDecimal(ratings),
                            ),
                        textAlign: TextAlign.end,
                        style: metadata,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeopleArt extends StatelessWidget {
  const _PeopleArt({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: const Icon(Icons.person_outline_rounded),
    );
    if (url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: AppImageCache.manager,
      memCacheWidth: 250,
      fit: BoxFit.cover,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}
