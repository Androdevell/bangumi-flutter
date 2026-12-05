import 'package:flutter/material.dart';

import '../../app/app_links.dart';
import '../../app/app_motion.dart';
import '../../app/visual_style.dart';
import '../../widgets/liquid_glass.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models.dart';
import '../../widgets/subject_card.dart';
import '../../widgets/quiet_header_actions.dart';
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

class _DiscoverBrand extends StatelessWidget {
  const _DiscoverBrand({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      key: const ValueKey('discover-brand'),
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.primary.withValues(alpha: .09),
              colors.surface,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.live_tv_rounded, size: 19, color: colors.primary),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

enum _DiscoverAction { refresh, openLink }

class _DiscoverMoreMenu extends StatelessWidget {
  const _DiscoverMoreMenu({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return PopupMenuButton<_DiscoverAction>(
      key: const ValueKey('discover-more'),
      tooltip: strings.t('more'),
      icon: const Icon(Icons.more_horiz_rounded),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: colors.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      elevation: highContrast ? 0 : 6,
      shadowColor: colors.shadow.withValues(alpha: .17),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colors.outlineVariant.withValues(
            alpha: highContrast ? 1 : .55,
          ),
        ),
      ),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      constraints: const BoxConstraints(minWidth: 192, maxWidth: 288),
      popUpAnimationStyle:
          AppMotionPolicy.reduce(context) ? AnimationStyle.noAnimation : null,
      onSelected: (action) {
        switch (action) {
          case _DiscoverAction.refresh:
            onRefresh();
          case _DiscoverAction.openLink:
            AppLinkDispatcher.prompt(context);
        }
      },
      itemBuilder:
          (_) => [
            for (final (action, icon, label) in [
              (_DiscoverAction.refresh, Icons.refresh_rounded, 'refresh'),
              (_DiscoverAction.openLink, Icons.link_rounded, 'openBgmLink'),
            ])
              PopupMenuItem(
                key: ValueKey('discover-menu-${action.name}'),
                value: action,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: colors.onSurfaceVariant),
                    const SizedBox(width: 10),
                    Flexible(child: Text(strings.t(label))),
                  ],
                ),
              ),
          ],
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
                      Expanded(
                        child: _DiscoverBrand(label: s.t('bangumiBrand')),
                      ),
                      QuietHeaderActions(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const NotificationButton(),
                            const SizedBox(width: 4),
                            _DiscoverMoreMenu(onRefresh: onRefresh),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    s.t('discover'),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontSize: 34,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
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
