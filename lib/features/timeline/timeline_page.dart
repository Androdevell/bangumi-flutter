import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../app/app_motion.dart';
import '../../app/visual_style.dart';
import '../../core/app_strings.dart';
import '../../core/models.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/network/app_image_cache.dart';
import '../../data/bangumi_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/ios_navigation_glass.dart';
import '../../widgets/bangumi_rich_text.dart';
import '../community/reaction_picker.dart';
import '../subject/subject_detail_page.dart';
import '../user/user_profile_page.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({
    super.key,
    required this.repository,
    this.sessionRevision = 0,
  });
  final int sessionRevision;

  final BangumiRepository repository;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  int _filter = 0;
  late Future<List<TimelineEntry>> _entries = _load();

  @override
  void didUpdateWidget(covariant TimelinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionRevision != widget.sessionRevision ||
        oldWidget.repository != widget.repository) {
      if (!widget.repository.isLoggedIn && _filter == 1) _filter = 0;
      _entries = _load();
    }
  }

  Future<List<TimelineEntry>> _load() => widget.repository.fetchTimeline(
    mode: _filter == 1 ? 'friends' : 'all',
    category: _filter == 2 ? 5 : null,
  );

  Future<void> _reload() async {
    invalidateRepositoryCache(widget.repository);
    final future = _load();
    setState(() {
      _entries = future;
    });
    try {
      await future;
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  void _select(int value) {
    if (value == _filter) return;
    setState(() {
      _filter = value;
      _entries = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = IosFloatingTabBody.bottomInsetOf(context);
    return SafeArea(
      bottom: bottomInset == 0,
      child: ContentFrame(
        maxWidth: 760,
        child: FutureBuilder<List<TimelineEntry>>(
          future: _entries,
          builder: (context, snapshot) {
            final entries = snapshot.data ?? const <TimelineEntry>[];
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                key: const PageStorageKey('timeline-scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(18, 18, 18, 24 + bottomInset),
                children: [
                  PageHeader(
                    title: AppStrings.timeline,
                    glassActions: !IosGlassSurface.isIos(context),
                    subtitle: '收藏、进度、吐槽与社区动态',
                    actions: [
                      IconButton(
                        tooltip: '刷新',
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _TimelineFilters(
                    selected: _filter,
                    allowFriends: widget.repository.isLoggedIn,
                    onSelect: _select,
                  ),
                  const SizedBox(height: 18),
                  if (_filter == 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        AppLocalizations.of(
                          context,
                        ).t('timelineLocalFilterHint'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (snapshot.connectionState != ConnectionState.done &&
                      entries.isEmpty)
                    const LoadingView()
                  else if (snapshot.hasError && entries.isEmpty)
                    NetworkErrorView(error: snapshot.error!, onRetry: _reload)
                  else if (entries.isEmpty)
                    EmptyView(message: _filter == 1 ? '登录后可查看好友动态' : '暂无动态')
                  else
                    ..._buildGroupedEntries(entries),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildGroupedEntries(List<TimelineEntry> entries) {
    final widgets = <Widget>[];
    String? lastDate;
    for (final entry in entries) {
      final date = _dateLabel(entry.createdAt);
      if (date != lastDate) {
        if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 12));
        widgets.add(_DateHeader(label: date));
        widgets.add(const SizedBox(height: 8));
        lastDate = date;
      }
      widgets.add(
        _TimelineTile(
          key: ValueKey(
            'timeline:${entry.id}:${widget.repository.currentUsername}',
          ),
          entry: entry,
          repository: widget.repository,
        ),
      );
    }
    return widgets;
  }
}

class _TimelineFilters extends StatelessWidget {
  const _TimelineFilters({
    required this.selected,
    required this.allowFriends,
    required this.onSelect,
  });

  final int selected;
  final bool allowFriends;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ios = IosGlassSurface.isIos(context);
    final colors = Theme.of(context).colorScheme;
    final control = SegmentedButton<int>(
      key: const ValueKey('timeline-filters'),
      style:
          ios
              ? SegmentedButton.styleFrom(
                foregroundColor: colors.onSurfaceVariant,
                selectedForegroundColor: colors.primary,
                backgroundColor: Colors.transparent,
                selectedBackgroundColor: colors.primary.withValues(alpha: .09),
                side: BorderSide.none,
                minimumSize: const Size(44, 44),
              )
              : null,
      expandedInsets: EdgeInsets.zero,
      segments: [
        const ButtonSegment(value: 0, label: Text('全部')),
        ButtonSegment(value: 1, label: const Text('好友'), enabled: allowFriends),
        const ButtonSegment(value: 2, label: Text('吐槽')),
      ],
      selected: {selected},
      showSelectedIcon: false,
      onSelectionChanged: (values) => onSelect(values.first),
    );
    if (ios) {
      return Material(
        color: Color.alphaBlend(
          colors.onSurface.withValues(alpha: .045),
          colors.surface,
        ),
        shape: const StadiumBorder(),
        child: Padding(padding: const EdgeInsets.all(3), child: control),
      );
    }
    if (!AppVisualStyle.glass(context)) return control;
    return IosGlassSurface(
      radius: 24,
      subdued: true,
      child: Padding(padding: const EdgeInsets.all(3), child: control),
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.calendar_today_outlined,
        size: 16,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(width: 8),
      Text(label, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(width: 12),
      const Expanded(child: Divider()),
    ],
  );
}

class _TimelineTile extends StatefulWidget {
  const _TimelineTile({
    super.key,
    required this.entry,
    required this.repository,
  });
  final TimelineEntry entry;
  final BangumiRepository repository;

  @override
  State<_TimelineTile> createState() => _TimelineTileState();
}

class _TimelineTileState extends State<_TimelineTile> {
  late String? _selectedValue = widget.entry.reactionBy(
    widget.repository.currentUsername,
  );
  late final Map<String, int> _reactions = Map.of(widget.entry.reactions);
  bool _busy = false;
  int _revision = 0;

  @override
  void didUpdateWidget(covariant _TimelineTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry != widget.entry) {
      _revision++;
      _selectedValue = widget.entry.reactionBy(
        widget.repository.currentUsername,
      );
      _reactions
        ..clear()
        ..addAll(widget.entry.reactions);
    }
  }

  Future<void> _react() async {
    if (!widget.repository.isLoggedIn) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先登录后再贴贴')));
      return;
    }
    if (_busy) return;
    final revision = _revision;
    final entry = widget.entry;
    setState(() => _busy = true);
    try {
      final picked = await showReactionPicker(
        context,
        selectedValue: _selectedValue,
      );
      if (picked == null || !mounted || revision != _revision) return;
      final nextValue = picked.isEmpty ? null : picked;
      await widget.repository.setTimelineReaction(entry.id, nextValue);
      if (!mounted || revision != _revision) return;
      setState(() {
        if (_selectedValue != null) {
          _reactions[_selectedValue!] = (_reactions[_selectedValue!] ?? 1) - 1;
        }
        if (nextValue != null) {
          _reactions[nextValue] = (_reactions[nextValue] ?? 0) + 1;
        }
        _reactions.removeWhere((_, count) => count <= 0);
        _selectedValue = nextValue;
      });
    } on Object catch (error) {
      if (mounted && revision == _revision) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openUser() {
    if (widget.entry.username.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => UserProfilePage(
              username: widget.entry.username,
              repository: widget.repository,
            ),
      ),
    );
  }

  void _openSubject() {
    final entry = widget.entry;
    if (entry.subjectId <= 0) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => SubjectDetailPage(
              subject: Subject(
                id: entry.subjectId,
                title: entry.subject,
                imageUrl: entry.imageUrl,
              ),
              heroTag: 'timeline-${entry.id}-${entry.subjectId}',
              repository: widget.repository,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasSubject =
        entry.subjectId > 0 ||
        entry.imageUrl.isNotEmpty ||
        entry.detail.isNotEmpty;
    final metadata = [
      entry.action,
      entry.relativeTime(),
      entry.sourceName,
    ].where((value) => value.isNotEmpty).join(' · ');
    return TweenAnimationBuilder<double>(
      duration: AppMotionPolicy.duration(context, 220),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: entry.username.isEmpty ? null : _openUser,
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: entry.color.withValues(
                                alpha: .14,
                              ),
                              foregroundColor: colors.onSurface,
                              foregroundImage:
                                  entry.avatarUrl.isEmpty
                                      ? null
                                      : CachedNetworkImageProvider(
                                        entry.avatarUrl,
                                        cacheManager: AppImageCache.manager,
                                        maxWidth: 160,
                                      ),
                              child: Text(
                                entry.user.isEmpty
                                    ? '?'
                                    : entry.user.characters.first,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.user,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  if (metadata.isNotEmpty)
                                    Text(
                                      metadata,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _selectedValue == null ? '贴贴' : '更换表情',
                      onPressed: _busy ? null : _react,
                      color: colors.onSurfaceVariant,
                      icon:
                          _selectedValue == null
                              ? const Icon(
                                Icons.add_reaction_outlined,
                                size: 20,
                              )
                              : BangumiReactionImage(
                                value: _selectedValue!,
                                size: 20,
                              ),
                    ),
                  ],
                ),
                if (hasSubject) ...[
                  const SizedBox(height: 12),
                  _TimelineSubject(
                    entry: entry,
                    onTap: entry.subjectId > 0 ? _openSubject : null,
                  ),
                ] else if (entry.subject.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  BangumiRichText(entry.subject, selectable: false),
                ],
                if (_reactions.isNotEmpty || entry.replies > 0) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: ReactionSummary(reactions: _reactions)),
                      if (entry.replies > 0) ...[
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 15,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${entry.replies}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelineSubject extends StatelessWidget {
  const _TimelineSubject({required this.entry, required this.onTap});
  final TimelineEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fallback = ColoredBox(
      color: colors.primaryContainer,
      child: Icon(
        Icons.bookmarks_outlined,
        size: 23,
        color: colors.onPrimaryContainer,
      ),
    );
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: SizedBox(
                  width: 50,
                  height: 66,
                  child:
                      entry.imageUrl.isEmpty
                          ? fallback
                          : CachedNetworkImage(
                            imageUrl: entry.imageUrl,
                            cacheManager: AppImageCache.manager,
                            memCacheWidth: 160,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => fallback,
                          ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.subject,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (entry.detail.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      BangumiRichText(
                        entry.detail,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        selectable: false,
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _dateLabel(DateTime? date) {
  if (date == null) return '时间未知';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return '今天';
  if (difference == 1) return '昨天';
  return '${date.month}月${date.day}日';
}
