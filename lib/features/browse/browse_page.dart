import 'package:flutter/material.dart';

import '../../app/visual_style.dart';
import '../../app/app_motion.dart';
import '../../core/app_strings.dart';
import '../../core/models.dart';
import '../../core/paged_controller.dart';
import '../../widgets/paged_footer.dart';
import '../../data/bangumi_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/ios_navigation_glass.dart';
import '../../widgets/subject_card.dart';
import '../search/subject_search_page.dart';
import '../subject/subject_navigation.dart';

class BrowsePage extends StatefulWidget {
  const BrowsePage({super.key, required this.repository});

  final BangumiRepository repository;

  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  int _type = 0;
  int _sort = 0;
  late final PagedController<Subject> _subjects = PagedController(
    load:
        (cursor) => subjectPage(
          widget.repository,
          type: _types[_type].$2,
          sort: _sorts[_sort].$2,
          page: cursor + 1,
        ),
    idOf: (subject) => subject.id,
    pageBased: true,
  );

  @override
  void initState() {
    super.initState();
    _subjects.reset();
  }

  @override
  void dispose() {
    _subjects.dispose();
    super.dispose();
  }

  static const _types = [
    ('动画', 2, Icons.live_tv_rounded),
    ('书籍', 1, Icons.menu_book_rounded),
    ('音乐', 3, Icons.album_outlined),
    ('游戏', 4, Icons.sports_esports_outlined),
    ('三次元', 6, Icons.movie_outlined),
  ];
  static const _sorts = [('热门', 'trends'), ('评分', 'rank'), ('日期', 'date')];

  Future<void> _reload() async {
    invalidateRepositoryCache(widget.repository);
    await _subjects.reset(keepItems: true);
    if (mounted && _subjects.error != null && _subjects.items.isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${_subjects.error}')));
    }
  }

  void _changeFilters({int? type, int? sort}) {
    if ((type == null || type == _type) && (sort == null || sort == _sort)) {
      return;
    }
    setState(() {
      if (type != null) _type = type;
      if (sort != null) _sort = sort;
    });
    _subjects.reset();
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeader(title: AppStrings.browse),
            const SizedBox(height: 14),
            _BrowseSearch(
              onTap:
                  () => showSubjectSearch(
                    context: context,
                    repository: widget.repository,
                    type: _types[_type].$2,
                  ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final cellWidth = constraints.maxWidth / _types.length;
                final labelWidth =
                    MediaQuery.textScalerOf(context).scale(13) * 3 + 12;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0; index < _types.length; index++)
                        SizedBox(
                          width: cellWidth.clamp(labelWidth, labelWidth + 55),
                          child: _TypeButton(
                            label: _types[index].$1,
                            icon: _types[index].$3,
                            selected: index == _type,
                            onTap: () => _changeFilters(type: index),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_types[_type].$1}条目',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                PopupMenuButton<int>(
                  tooltip: '排序',
                  initialValue: _sort,
                  onSelected: (value) => _changeFilters(sort: value),
                  itemBuilder:
                      (_) => [
                        for (var index = 0; index < _sorts.length; index++)
                          CheckedPopupMenuItem(
                            checked: index == _sort,
                            value: index,
                            child: Text('${_sorts[index].$1}排序'),
                          ),
                      ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sort_rounded,
                          size: 18,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _sorts[_sort].$1,
                          style: theme.textTheme.labelLarge,
                        ),
                        const Icon(Icons.expand_more_rounded, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _subjectGrid(List<Subject> subjects) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        const gap = 12.0;
        final width = constraints.crossAxisExtent;
        final scaler = MediaQuery.textScalerOf(context);
        final titleSize = scaler.scale(theme.textTheme.titleMedium!.fontSize!);
        final columns = ((width + gap) / (titleSize * 8 + gap)).floor().clamp(
          1,
          (width / 190).round().clamp(2, 6),
        );
        final coverWidth = (width - gap * (columns - 1)) / columns;
        final captionHeight =
            titleSize * 2.5 +
            scaler.scale(theme.textTheme.bodySmall!.fontSize!) * 1.2 +
            26;
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: 16,
            mainAxisExtent: coverWidth * 1.30 + captionHeight,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => SubjectCard(
              posterFirst: true,
              subject: subjects[index],
              heroTag: 'browse-$index-${subjects[index].id}',
              onTap:
                  () => openSubjectDetails(
                    context,
                    subject: subjects[index],
                    repository: widget.repository,
                    heroTag: 'browse-$index-${subjects[index].id}',
                  ),
            ),
            childCount: subjects.length,
          ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bottomInset = IosFloatingTabBody.bottomInsetOf(context);
    return SafeArea(
      bottom: bottomInset == 0,
      child: ContentFrame(
        child: ListenableBuilder(
          listenable: _subjects,
          builder: (context, _) {
            final subjects = _subjects.items;
            return RefreshIndicator(
              onRefresh: _reload,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0 &&
                      notification.metrics.extentAfter < 400 &&
                      _subjects.error == null) {
                    _subjects.loadMore();
                  }
                  return false;
                },
                child: CustomScrollView(
                  key: const PageStorageKey('browse-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _header(context),
                    if (_subjects.loading && subjects.isEmpty)
                      const SliverFillRemaining(child: LoadingView())
                    else if (_subjects.error != null && subjects.isEmpty)
                      SliverFillRemaining(
                        child: NetworkErrorView(
                          error: _subjects.error!,
                          onRetry: _reload,
                        ),
                      )
                    else if (subjects.isEmpty)
                      const SliverFillRemaining(child: EmptyView())
                    else
                      _subjectGrid(subjects),
                    if (subjects.isNotEmpty)
                      SliverToBoxAdapter(
                        child: PagedFooter(
                          loading: _subjects.loading,
                          hasMore: _subjects.hasMore,
                          error: _subjects.error,
                          onLoadMore: _subjects.loadMore,
                        ),
                      ),
                    if (bottomInset > 0)
                      SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  const _TypeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            AnimatedContainer(
              duration: AppMotionPolicy.duration(context, 180),
              width: 48,
              height: 36,
              decoration: BoxDecoration(
                color:
                    selected
                        ? colors.primary.withValues(alpha: .13)
                        : colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrowseSearch extends StatelessWidget {
  const _BrowseSearch({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (IosGlassSurface.isIos(context)) {
      return TextButton(
        key: const ValueKey('browse-search'),
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: Color.alphaBlend(
            colors.onSurface.withValues(alpha: .045),
            colors.surface,
          ),
          foregroundColor: colors.onSurfaceVariant,
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          side:
              MediaQuery.highContrastOf(context)
                  ? BorderSide(color: colors.outline)
                  : null,
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: 23),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppStrings.searchHint,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final glass = AppVisualStyle.glass(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    );
    final field = TextField(
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        hintText: AppStrings.searchHint,
        prefixIcon: const Icon(Icons.search_rounded),
        border: border,
        enabledBorder: border,
        filled: !glass,
        fillColor: colors.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 11,
          horizontal: 14,
        ),
      ),
    );
    return glass
        ? IosGlassSurface(radius: 24, subdued: true, child: field)
        : field;
  }
}
