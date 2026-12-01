import 'package:flutter/material.dart';

import '../../app/app_links.dart';
import '../../app/visual_style.dart';
import '../../widgets/liquid_glass.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models.dart';
import '../../widgets/subject_card.dart';
import '../notifications/notification_host.dart';

const _springArt = 'assets/branding/discover_spring.png';

class _SpringLandscape extends StatelessWidget {
  const _SpringLandscape();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final dark = theme.brightness == Brightness.dark;
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: surface),
          Image.asset(
            _springArt,
            fit: BoxFit.cover,
            opacity: AlwaysStoppedAnimation(dark ? .18 : .85),
          ),
          if (!dark)
            // 只提亮左侧文字区，右侧花枝保持原色。
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0x4DFFFFFF),
                    Color(0x14FFFFFF),
                    Color(0x00FFFFFF),
                  ],
                  stops: [0, .48, .82],
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [surface.withAlpha(10), surface.withAlpha(0), surface],
                stops: const [0, .72, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SpringCalendarHeader extends StatelessWidget {
  const SpringCalendarHeader({
    super.key,
    required this.days,
    required this.day,
    required this.onDay,
    required this.onSearch,
    required this.count,
    required this.grid,
    required this.onToggle,
    required this.onRefresh,
  });
  final List<String> days;
  final int day;
  final int? count;
  final bool grid;
  final ValueChanged<int> onDay;
  final VoidCallback onSearch, onToggle, onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            if (!AppVisualStyle.usesPureWhite(context))
              const Positioned.fill(child: _SpringLandscape()),
            Padding(
              padding: EdgeInsets.fromLTRB(
                17,
                MediaQuery.paddingOf(context).top + 3,
                17,
                10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Image.asset(
                          'assets/branding/app_icon_source.png',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('bangumiBrand'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'B A N G U M I',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 8,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const NotificationButton(),
                      PopupMenuButton<String>(
                        tooltip: s.t('more'),
                        icon: const Icon(Icons.more_horiz),
                        onSelected: (action) {
                          if (action == 'refresh') {
                            onRefresh();
                          } else {
                            AppLinkDispatcher.prompt(context);
                          }
                        },
                        itemBuilder:
                            (_) => [
                              for (final action in ['refresh', 'openBgmLink'])
                                PopupMenuItem(
                                  value: action,
                                  child: Text(s.t(action)),
                                ),
                            ],
                      ),
                    ],
                  ),
                  Text(
                    s.t('discover'),
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontSize: 36,
                      height: 1.15,
                      letterSpacing: -.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Material(
                    color: colors.surface.withAlpha(162),
                    shape: StadiumBorder(
                      side: BorderSide(color: colors.primary.withAlpha(62)),
                    ),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: onSearch,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                s.t('searchHint'),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 8, 9, 0),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                color: colors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('todayBroadcast'),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: s.t(grid ? 'listView' : 'gridView'),
                onPressed: onToggle,
                icon: Icon(
                  grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
                ),
              ),
            ],
          ),
        ),
        if (count != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: Text(
              s.t('broadcastCount').replaceAll('{count}', '$count'),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Semantics(
                    selected: day == i,
                    button: true,
                    child: InkWell(
                      onTap: () => onDay(i),
                      customBorder: const StadiumBorder(),
                      child: Container(
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color:
                                day == i
                                    ? colors.primaryContainer
                                    : Colors.transparent,
                          ),
                          child: Text(
                            days[i],
                            style: theme.textTheme.labelLarge?.copyWith(
                              color:
                                  day == i
                                      ? colors.onPrimaryContainer
                                      : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class SpringCalendarGrid extends StatelessWidget {
  const SpringCalendarGrid({
    super.key,
    required this.subjects,
    required this.day,
    required this.onOpen,
    this.loading = false,
  });
  final List<Subject> subjects;
  final int day;
  final bool loading;
  final void Function(Subject, String) onOpen;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final columns = (constraints.crossAxisExtent / 240).ceil().clamp(
            2,
            6,
          );
          final width =
              (constraints.crossAxisExtent - 8 * (columns - 1)) / columns;
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 8,
              mainAxisSpacing: 14,
              mainAxisExtent:
                  width * .78 +
                  MediaQuery.textScalerOf(context).scale(16) * 4.3 +
                  2,
            ),
            itemCount: loading ? 6 : subjects.length,
            itemBuilder: (context, index) {
              if (loading) {
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                  ),
                );
              }
              final subject = subjects[index];
              final tag = 'discover-$day-${subject.id}';
              final tile = InkWell(
                key: ValueKey('calendar:$day:${subject.id}'),
                onTap: () => onOpen(subject, tag),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: width * .78,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SubjectPosterHero(subject: subject, tag: tag),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              subject.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (subject.score > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                '★ ${subject.score.toStringAsFixed(1)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        subject.calendarTags.isEmpty
                            ? subject.subtitle
                            : subject.calendarTags,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              );
              return AppVisualStyle.usesPureWhite(context)
                  ? AdaptiveCard(child: tile)
                  : tile;
            },
          );
        },
      ),
    );
  }
}
