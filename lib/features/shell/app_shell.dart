import '../../app/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_strings.dart';
import '../../core/auth/auth_service.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/settings/app_preferences.dart';
import '../../data/bangumi_repository.dart';
import '../browse/browse_page.dart';
import '../discover/discover_page.dart';
import '../profile/profile_page.dart';
import '../rakuen/rakuen_page.dart';
import '../timeline/timeline_page.dart';
import '../notifications/notification_host.dart';
import '../../app/visual_style.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/ios_navigation_glass.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.repository,
    required this.authService,
    required this.themeMode,
    required this.onToggleTheme,
    required this.locale,
    required this.onLocaleChanged,
    required this.appIconStyle,
    required this.onAppIconStyleChanged,
    this.reduceMotion = false,
    this.onReduceMotionChanged,
  });

  final BangumiRepository repository;
  final AuthService? authService;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;
  final AppIconStyle appIconStyle;
  final ValueChanged<AppIconStyle> onAppIconStyleChanged;
  final bool reduceMotion;
  final ValueChanged<bool>? onReduceMotionChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late List<Widget> _pages;
  int _sessionRevision = 0;
  final Set<int> _visited = {0};
  String _authIdentity = '';
  String get _identity =>
      '${widget.authService?.sessionEpoch}:${widget.authService?.user?.id}:${widget.authService?.user?.username}';

  @override
  void initState() {
    super.initState();
    _authIdentity = _identity;
    _pages = _createPages();
    widget.authService?.addListener(_authChanged);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pages = _createPages();
    if (oldWidget.authService != widget.authService) {
      oldWidget.authService?.removeListener(_authChanged);
      widget.authService?.addListener(_authChanged);
      _authChanged();
    }
  }

  void _authChanged() {
    if (_identity == _authIdentity) return;
    _authIdentity = _identity;
    invalidateRepositoryCache(widget.repository);
    setState(() {
      _sessionRevision++;
      _pages = _createPages();
    });
  }

  @override
  void dispose() {
    widget.authService?.removeListener(_authChanged);
    super.dispose();
  }

  List<Widget> _createPages() => [
    DiscoverPage(repository: widget.repository),
    TimelinePage(
      repository: widget.repository,
      sessionRevision: _sessionRevision,
    ),
    BrowsePage(repository: widget.repository),
    RakuenPage(
      repository: widget.repository,
      sessionRevision: _sessionRevision,
    ),
    ProfilePage(
      authService: widget.authService,
      repository: widget.repository,
      themeMode: widget.themeMode,
      onToggleTheme: widget.onToggleTheme,
      locale: widget.locale,
      onLocaleChanged: widget.onLocaleChanged,
      appIconStyle: widget.appIconStyle,
      onAppIconStyleChanged: widget.onAppIconStyleChanged,
      reduceMotion: widget.reduceMotion,
      onReduceMotionChanged: widget.onReduceMotionChanged,
    ),
  ];

  List<_AppDestination> _destinations(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return [
      _AppDestination(
        strings.t('discover'),
        Icons.home_rounded,
        Icons.home_outlined,
      ),
      _AppDestination(
        strings.t('timeline'),
        Icons.view_timeline_rounded,
        Icons.view_timeline_outlined,
      ),
      _AppDestination(
        strings.t('browse'),
        Icons.explore_rounded,
        Icons.explore_outlined,
      ),
      _AppDestination(
        strings.t('rakuen'),
        Icons.forum_rounded,
        Icons.forum_outlined,
      ),
      _AppDestination(
        strings.t('profile'),
        Icons.account_circle_rounded,
        Icons.account_circle_outlined,
      ),
    ];
  }

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations(context);
    final strings = AppLocalizations.of(context);
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ios = Theme.of(context).platform == TargetPlatform.iOS;
          final showRail = constraints.maxWidth >= 760 && !ios;
          final extendRail = constraints.maxWidth >= 1180;
          final glass = AppVisualStyle.glass(context);
          final pages = _pages;
          final content = NotificationHost(
            repository: widget.repository,
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                for (var index = 0; index < pages.length; index++)
                  TickerMode(
                    enabled: index == _selectedIndex,
                    child:
                        _visited.contains(index)
                            ? pages[index]
                            : const SizedBox.shrink(),
                  ),
              ],
            ),
          );

          if (!showRail) {
            final floating = glass || ios;
            final nativeGlass = IosGlassSurface.enabled(context);
            final navigation =
                ios
                    ? _IosFloatingNavigation(
                      destinations: destinations,
                      selectedIndex: _selectedIndex,
                      nativeGlass: nativeGlass,
                      onSelected: _select,
                    )
                    : NavigationBar(
                      backgroundColor: floating ? Colors.transparent : null,
                      surfaceTintColor: floating ? Colors.transparent : null,
                      elevation: floating ? 0 : null,
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _select,
                      destinations: [
                        for (final item in destinations)
                          NavigationDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: item.label,
                          ),
                      ],
                    );
            return Scaffold(
              extendBody: floating,
              body: ios ? IosFloatingTabBody(child: content) : content,
              bottomNavigationBar:
                  floating
                      ? SafeArea(
                        top: false,
                        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Align(
                          heightFactor: 1,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child:
                                ios
                                    ? navigation
                                    : LiquidGlassSurface(
                                      blur: true,
                                      radius: 32,
                                      child: navigation,
                                    ),
                          ),
                        ),
                      )
                      : navigation,
            );
          }

          return Scaffold(
            body: Row(
              children: [
                _RailSurface(
                  glass: glass,
                  child: NavigationRail(
                    extended: extendRail,
                    minExtendedWidth: 212,
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _select,
                    groupAlignment: -0.35,
                    leading: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 22),
                      child: _BrandMark(
                        showLabel: extendRail,
                        iconStyle: widget.appIconStyle,
                      ),
                    ),
                    trailing: Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: IconButton(
                            tooltip: strings.t('toggleTheme'),
                            onPressed: widget.onToggleTheme,
                            icon: Icon(
                              Theme.of(context).brightness == Brightness.dark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                            ),
                          ),
                        ),
                      ),
                    ),
                    destinations: [
                      for (final item in destinations)
                        NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                ),
                if (!glass)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: Theme.of(context).dividerColor,
                  ),
                Expanded(child: content),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _IosFloatingNavigation extends StatelessWidget {
  const _IosFloatingNavigation({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.nativeGlass,
  });

  final List<_AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool nativeGlass;
  static const browseIndex = 2;
  static const height = 64.0;

  Widget _surface(Widget child) => IosGlassSurface(
    radius: height / 2,
    subdued: true,
    tintOpacity: .07,
    child: child,
  );

  void _tap(int index) {
    if (index == selectedIndex) return;
    HapticFeedback.selectionClick();
    onSelected(index);
  }

  Widget _button(BuildContext context, int index) {
    final destination = destinations[index];
    final selected = selectedIndex == index;
    final colors = Theme.of(context).colorScheme;
    final ink = selected ? colors.onPrimaryContainer : colors.onSurface;
    const icons = [
      Icons.public_outlined,
      Icons.calendar_today_outlined,
      Icons.explore_outlined,
      Icons.layers_outlined,
      Icons.person_outline_rounded,
    ];
    final shape = BorderRadius.circular(height / 2);
    return Semantics(
      key: ValueKey('ios-tab-$index'),
      label: destination.label,
      selected: selected,
      button: true,
      onTap: () => _tap(index),
      child: ExcludeSemantics(
        child: Tooltip(
          message: destination.label,
          child: IosGlassTapTarget(
            color:
                selected && index == browseIndex
                    ? colors.primaryContainer.withAlpha(nativeGlass ? 102 : 205)
                    : Colors.transparent,
            borderRadius: shape,
            onTap: () => _tap(index),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (index == 0)
                    CustomPaint(
                      size: const Size(25, 23),
                      painter: _OrbitIcon(ink),
                    )
                  else
                    Icon(icons[index], size: 23, color: ink),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: ink,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: KeyedSubtree(
            key: const ValueKey('ios-navigation-main'),
            child: _surface(
              Padding(
                padding: const EdgeInsets.all(4),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final mainTabs = [
                      for (var i = 0; i < destinations.length; i++)
                        if (i != browseIndex) i,
                    ];
                    final active = mainTabs.indexOf(selectedIndex);
                    final width = bounds.maxWidth / mainTabs.length;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        if (active >= 0)
                          AnimatedPositionedDirectional(
                            start: active * width,
                            top: 0,
                            bottom: 0,
                            width: width,
                            duration: AppMotionPolicy.duration(context, 220),
                            curve: Curves.easeOutCubic,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(height / 2),
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withAlpha(nativeGlass ? 145 : 215),
                              ),
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final index in mainTabs)
                              Expanded(child: _button(context, index)),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          key: const ValueKey('ios-navigation-browse'),
          width: height,
          child: _surface(
            Padding(
              padding: const EdgeInsets.all(4),
              child: _button(context, browseIndex),
            ),
          ),
        ),
      ],
    ),
  );
}

class _OrbitIcon extends CustomPainter {
  const _OrbitIcon(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-.52);
    final pen =
        Paint()
          ..color = color
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset.zero, 7.5, pen);
    final ring = Rect.fromCenter(center: Offset.zero, width: 25, height: 7);
    canvas.drawArc(ring, -.92, 5.0, false, pen);
  }

  @override
  bool shouldRepaint(_OrbitIcon oldDelegate) => color != oldDelegate.color;
}

class _RailSurface extends StatelessWidget {
  const _RailSurface({required this.glass, required this.child});
  final bool glass;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      glass
          ? Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: LiquidGlassSurface(blur: true, radius: 28, child: child),
          )
          : child;
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.showLabel, required this.iconStyle});

  final bool showLabel;
  final AppIconStyle iconStyle;

  @override
  Widget build(BuildContext context) {
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: Image.asset(
        iconStyle == AppIconStyle.anime
            ? 'assets/branding/app_icon_anime.png'
            : 'assets/branding/app_icon_source.png',
        width: 38,
        height: 38,
        fit: BoxFit.cover,
      ),
    );
    if (!showLabel) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 12),
        Text(AppStrings.appName, style: Theme.of(context).textTheme.titleLarge),
      ],
    );
  }
}

class _AppDestination {
  const _AppDestination(this.label, this.selectedIcon, this.icon);

  final String label;
  final IconData selectedIcon;
  final IconData icon;
}
