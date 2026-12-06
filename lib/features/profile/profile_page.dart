import '../../core/settings/app_icon_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import '../../app/visual_style.dart';
import '../../widgets/glass_sheet.dart';
import '../../app/app_links.dart';
import '../notifications/notification_host.dart';
import '../messages/private_messages_page.dart';

import '../../core/auth/auth_service.dart';
import '../../core/community_models.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/network/app_image_cache.dart';
import '../../core/settings/app_preferences.dart';
import '../../core/settings/theme_preferences.dart';
import '../../core/update/app_update_service.dart';
import '../../data/bangumi_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/ios_navigation_glass.dart';
import '../../widgets/quiet_header_actions.dart';
import '../../widgets/windows_network_setting.dart';
import '../../widgets/third_party_preview_setting.dart';
import '../../widgets/rich_comment_image.dart';
import '../../domain/repositories/account_settings_repository.dart';
import 'editor/profile_editor_page.dart';
import '../../domain/repositories/privacy_repository.dart';
import 'privacy/privacy_page.dart';
import '../auth/login_page.dart';
import '../user/user_profile_page.dart';
import '../../app/theme_controller.dart';
import 'theme_settings_page.dart';
import 'network_diagnostics_page.dart';
import 'update_page.dart';
import '../../core/cache/app_cache_service.dart';
import '../../domain/models/cache_usage.dart';
import 'cache/cache_management_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.authService,
    required this.repository,
    required this.themeMode,
    required this.onToggleTheme,
    required this.locale,
    required this.onLocaleChanged,
    required this.appIconStyle,
    required this.onAppIconStyleChanged,
    this.reduceMotion = false,
    this.onReduceMotionChanged,
  });

  final AuthService? authService;
  final BangumiRepository repository;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;
  final AppIconStyle appIconStyle;
  final ValueChanged<AppIconStyle> onAppIconStyleChanged;
  final bool reduceMotion;
  final ValueChanged<bool>? onReduceMotionChanged;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _profileUsername = '';
  Future<CommunityUser>? _profile;
  late final AppUpdateService _updateService = AppUpdateService();
  late final Future<String> _appVersion = _updateService.currentVersion();

  AppLocalizations get _strings => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    widget.repository.collectionChanges.addListener(_refreshProfile);
    widget.authService?.addListener(_refreshProfile);
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      oldWidget.authService?.removeListener(_refreshProfile);
      widget.authService?.addListener(_refreshProfile);
      _profile = null;
    }
    if (oldWidget.repository != widget.repository) {
      oldWidget.repository.collectionChanges.removeListener(_refreshProfile);
      widget.repository.collectionChanges.addListener(_refreshProfile);
      _refreshProfile();
    }
  }

  void _refreshProfile() {
    if (mounted) {
      setState(() {
        _profile = null;
      });
    }
  }

  @override
  void dispose() {
    widget.repository.collectionChanges.removeListener(_refreshProfile);
    widget.authService?.removeListener(_refreshProfile);
    _updateService.close();
    super.dispose();
  }

  Future<CommunityUser>? _ensureProfile(String username) {
    if (username.isEmpty) return null;
    if (_profile == null || _profileUsername != username) {
      _profileUsername = username;
      _profile = fetchUserSummary(widget.repository, username, fresh: true);
    }
    return _profile;
  }

  Future<void> _openCacheManagement() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder:
          (_) => CacheManagementPage(
            service: AppCacheService(
              responses:
                  widget.repository is ResponseCacheMaintenance
                      ? widget.repository as ResponseCacheMaintenance
                      : null,
            ),
          ),
    ),
  );

  Future<void> _testNetwork() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NetworkDiagnosticsPage()),
    );
  }

  Future<void> _checkUpdate() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const UpdatePage()));
  }

  Future<void> _openLogin() async {
    final authService = widget.authService;
    if (authService == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => LoginPage(authService: authService)),
    );
  }

  Future<bool> _verifyWebSession() async {
    final auth = widget.authService;
    if (auth == null || !auth.isLoggedIn) return false;
    return await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder:
                (_) => LoginPage(
                  authService: auth,
                  expectedUsername: auth.user!.username,
                ),
          ),
        ) ==
        true;
  }

  Future<void> _logout() async {
    final authService = widget.authService;
    if (authService == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_strings.t('logout')),
            content: Text(_strings.t('logoutMessage')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(_strings.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(_strings.t('logoutAction')),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    try {
      await authService.logout();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_strings.t('operationFailed'))));
    }
  }

  void _openMyProfile(int initialIndex) {
    final username = widget.authService?.user?.username ?? '';
    if (username.isEmpty) {
      _openLogin();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => UserProfilePage(
              username: username,
              repository: widget.repository,
              initialIndex: initialIndex,
            ),
      ),
    );
  }

  Future<void> _chooseLanguage() async {
    final selected = await showGlassSheet<Locale>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(_strings.t('language')),
                ),
                for (final item in const [
                  (Locale('zh'), '中文'),
                  (Locale('en'), 'English'),
                  (Locale('ja'), '日本語'),
                ])
                  RadioListTile<String>(
                    value: item.$1.languageCode,
                    groupValue: widget.locale.languageCode,
                    title: Text(item.$2),
                    onChanged: (_) => Navigator.pop(context, item.$1),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
    );
    if (selected != null) widget.onLocaleChanged(selected);
  }

  Future<void> _chooseAppIcon() async {
    final selected = await showGlassSheet<AppIconStyle>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.apps_rounded),
                  title: Text(_strings.t('appIcon')),
                ),
                _IconChoice(
                  style: AppIconStyle.classic,
                  selected: widget.appIconStyle,
                  label: _strings.t('classicIcon'),
                  asset: AppIconService.previewAsset(context),
                ),
                _IconChoice(
                  style: AppIconStyle.anime,
                  selected: widget.appIconStyle,
                  label: _strings.t('animeIcon'),
                  asset: 'assets/branding/app_icon_anime.png',
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
    );
    if (selected != null && mounted) widget.onAppIconStyleChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final authService = widget.authService;
    if (authService != null) {
      return AnimatedBuilder(
        animation: authService,
        builder: (_, __) => _buildPage(context),
      );
    }
    return _buildPage(context);
  }

  Widget _buildPage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final strings = AppLocalizations.of(context);
    final user = widget.authService?.user;
    final ios = IosGlassSurface.isIos(context);
    final inboxActions = [
      PrivateMessageButton(repository: widget.repository),
      const NotificationButton(),
    ];
    final bottomInset = IosFloatingTabBody.bottomInsetOf(context);
    return SafeArea(
      bottom: bottomInset == 0,
      child: ContentFrame(
        maxWidth: 960,
        child: ListView(
          key: const PageStorageKey('profile-scroll'),
          padding: EdgeInsets.fromLTRB(24, 22, 24, 30 + bottomInset),
          children: [
            PageHeader(
              title: strings.t('profile'),
              subtitle: strings.t('profileSubtitle'),
              glassActions: !ios,
              actions:
                  ios
                      ? [
                        QuietHeaderActions(
                          key: const ValueKey('profile-inbox-actions'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: inboxActions,
                          ),
                        ),
                      ]
                      : inboxActions,
            ),
            const SizedBox(height: 22),
            SurfaceBlock(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 580;
                  final identity = Row(
                    children: [
                      CircleAvatar(
                        radius: 31,
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.primary,
                        backgroundImage:
                            user?.avatarUrl.isNotEmpty == true
                                ? CachedNetworkImageProvider(
                                  user!.avatarUrl,
                                  cacheManager: AppImageCache.manager,
                                  maxWidth:
                                      (62 *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .round(),
                                )
                                : null,
                        child:
                            user?.avatarUrl.isNotEmpty == true
                                ? null
                                : const Icon(Icons.person_outline_rounded),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? strings.t('guestMode'),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user == null
                                  ? strings.t('loginSync')
                                  : '@${user.username}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (widget.authService != null)
                        user == null
                            ? FilledButton.icon(
                              onPressed: _openLogin,
                              icon: const Icon(Icons.login_rounded),
                              label: Text(strings.t('login')),
                            )
                            : IconButton(
                              tooltip: strings.t('logout'),
                              onPressed: _logout,
                              icon: const Icon(Icons.logout_rounded),
                            ),
                    ],
                  );
                  final stats = FutureBuilder<CommunityUser>(
                    key: ValueKey(user?.username ?? 'guest'),
                    future: _ensureProfile(user?.username ?? ''),
                    builder: (context, snapshot) {
                      if (user != null && snapshot.hasError) {
                        return TextButton.icon(
                          key: const ValueKey('profile-stats-retry'),
                          onPressed: _refreshProfile,
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(strings.t('statsRetry')),
                        );
                      }
                      final values = user == null ? null : snapshot.data?.stats;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _Stat(
                            value:
                                values == null
                                    ? '--'
                                    : '${widget.repository.effectiveSubjectCollectionCount(user!.username, values.subjects)}',
                            label: strings.t('collections'),
                            syncing:
                                user != null &&
                                collectionCountIsSyncing(
                                  widget.repository,
                                  user.username,
                                ),
                          ),
                          _Stat(
                            value:
                                values == null
                                    ? '--'
                                    : '${values.characters + values.persons}',
                            label: strings.t('people'),
                          ),
                          _Stat(
                            value: values == null ? '--' : '${values.friends}',
                            label: strings.t('friends'),
                          ),
                        ],
                      );
                    },
                  );
                  if (compact) {
                    return Column(
                      children: [identity, const SizedBox(height: 22), stats],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: identity),
                      const SizedBox(width: 24),
                      SizedBox(width: 280, child: stats),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            Text(
              strings.t('shortcuts'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            _Shortcuts(
              children: [
                _Shortcut(
                  icon: Icons.bookmarks_outlined,
                  label: strings.t('myCollections'),
                  onTap: () => _openMyProfile(1),
                ),
                _Shortcut(
                  icon: Icons.theater_comedy_outlined,
                  label: strings.t('characterCollections'),
                  onTap: () => _openMyProfile(2),
                ),
                _Shortcut(
                  icon: Icons.article_outlined,
                  label: strings.t('myBlogs'),
                  onTap: () => _openMyProfile(3),
                ),
                _Shortcut(
                  icon: Icons.list_alt_outlined,
                  label: strings.t('myIndexes'),
                  onTap: () => _openMyProfile(4),
                ),
                _Shortcut(
                  icon: Icons.people_outline_rounded,
                  label: strings.t('myFriends'),
                  onTap: () => _openMyProfile(5),
                ),
                _Shortcut(
                  icon: Icons.timeline_rounded,
                  label: strings.t('myTimeline'),
                  onTap: () => _openMyProfile(6),
                ),
                _Shortcut(
                  icon: Icons.bar_chart_rounded,
                  label: strings.t('myStats'),
                  onTap: () => _openMyProfile(7),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              strings.t('account'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SurfaceBlock(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: Text(strings.t('accountProfile')),
                    subtitle: Text(
                      user == null
                          ? strings.t('loginToManage')
                          : '@${user.username}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: user == null ? _openLogin : () => _openMyProfile(0),
                  ),
                  if (widget.repository is AccountSettingsFeature)
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(strings.t('editProfile')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap:
                          user == null
                              ? _openLogin
                              : () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder:
                                        (_) => ProfileEditorPage(
                                          onRevalidate:
                                              widget.authService == null
                                                  ? null
                                                  : () async =>
                                                      await Navigator.of(
                                                        context,
                                                      ).push<bool>(
                                                        MaterialPageRoute(
                                                          builder:
                                                              (_) => LoginPage(
                                                                authService:
                                                                    widget
                                                                        .authService!,
                                                                expectedUsername:
                                                                    user.username,
                                                              ),
                                                        ),
                                                      ) ==
                                                      true,
                                          repository:
                                              (widget.repository
                                                      as AccountSettingsFeature)
                                                  .accountSettings,
                                        ),
                                  ),
                                );
                                _refreshProfile();
                              },
                    ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(strings.t('privacy')),
                    subtitle: Text(strings.t('privacyDescription')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap:
                        widget.repository is PrivacyFeature &&
                                widget.repository.isLoggedIn
                            ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder:
                                    (_) => PrivacyPage(
                                      onRevalidate:
                                          widget.authService == null
                                              ? null
                                              : _verifyWebSession,
                                      repository:
                                          (widget.repository as PrivacyFeature)
                                              .privacy,
                                    ),
                              ),
                            )
                            : null,
                  ),
                  if (previewServiceFor(widget.repository)
                      case final service?) ...[
                    const Divider(height: 1),
                    ThirdPartyPreviewSetting(service: service),
                  ],
                  const Divider(height: 1),
                  const CommentImageSetting(),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              strings.t('displayPerformance'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SurfaceBlock(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  if (AppThemeScope.maybeOf(context)
                      case final ThemeController controller)
                    ListTile(
                      key: const ValueKey('profile-theme-settings'),
                      leading: const Icon(Icons.color_lens_outlined),
                      title: Text(strings.t('themeColors')),
                      subtitle: Text(
                        strings.t(
                          controller.settings.style ==
                                  InterfaceStyle.liquidGlass
                              ? 'styleLiquidGlass'
                              : 'styleMaterial',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => ThemeSettingsPage(
                                    controller: controller,
                                    onChooseAppIcon: _chooseAppIcon,
                                    onReduceMotionChanged:
                                        widget.onReduceMotionChanged,
                                  ),
                            ),
                          ),
                    ),
                  if (Platform.isAndroid)
                    ListTile(
                      leading: const Icon(Icons.link),
                      title: Text(strings.t('supportedLinks')),
                      subtitle: Text(strings.t('supportedLinksHint')),
                      onTap: () async {
                        try {
                          await AppLinkDispatcher.channel.invokeMethod<bool>(
                            'openLinkSettings',
                          );
                        } on Object {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(strings.t('operationFailed')),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.translate_rounded),
                    title: Text(strings.t('language')),
                    subtitle: Text(strings.t('languageSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _chooseLanguage,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.asset(
                        AppIconService.previewAsset(
                          context,
                          widget.appIconStyle,
                        ),
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                      ),
                    ),
                    title: Text(strings.t('appIcon')),
                    subtitle: Text(
                      '${widget.appIconStyle == AppIconStyle.anime ? strings.t('animeIcon') : strings.t('classicIcon')} · '
                      '${strings.t(switch (Theme.of(context).platform) {
                        TargetPlatform.android => 'iconAndroidHint',
                        TargetPlatform.iOS => 'iconIosHint',
                        _ => 'iconDesktopHint',
                      })}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _chooseAppIcon,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.animation_outlined),
                    title: Text(strings.t('reduceMotion')),
                    subtitle: Text(strings.t('reduceMotionSubtitle')),
                    value: widget.reduceMotion,
                    onChanged: widget.onReduceMotionChanged,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              strings.t('dataNetwork'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SurfaceBlock(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.cleaning_services_outlined),
                    title: Text(strings.t('cacheManagement')),
                    subtitle: Text(strings.t('cacheManagementHint')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openCacheManagement,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.network_check_rounded),
                    title: Text(strings.t('networkDiagnostics')),
                    subtitle: Text(strings.t('networkDiagnosticsSubtitle')),
                    trailing: const Icon(Icons.play_arrow_rounded),
                    onTap: _testNetwork,
                  ),
                  const WindowsNetworkSetting(),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              strings.t('about'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SurfaceBlock(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('Bangumi Flutter'),
                    subtitle: FutureBuilder<String>(
                      future: _appVersion,
                      builder:
                          (_, snapshot) => Text(
                            '${strings.t('version')} ${snapshot.data ?? strings.t('loading')}',
                          ),
                    ),
                  ),
                  if (!Platform.isIOS) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.system_update_outlined),
                      title: Text(strings.t('checkUpdate')),
                      subtitle: Text(strings.t('checkUpdateSubtitle')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _checkUpdate,
                    ),
                  ],
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.api_outlined),
                    title: Text(strings.t('dataSource')),
                    subtitle: const Text('Bangumi Next API · next.bgm.tv'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.syncing = false});

  final String value;
  final String label;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          if (syncing)
            Text(
              AppLocalizations.of(context).t('collectionSyncing'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.style,
    required this.selected,
    required this.label,
    required this.asset,
  });

  final AppIconStyle style;
  final AppIconStyle selected;
  final String label;
  final String asset;

  @override
  Widget build(BuildContext context) => RadioListTile<AppIconStyle>(
    value: style,
    groupValue: selected,
    secondary: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: Image.asset(asset, width: 46, height: 46, fit: BoxFit.cover),
    ),
    title: Text(label),
    onChanged: (value) => Navigator.pop(context, value),
  );
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    if (!AppVisualStyle.glass(context)) {
      return Wrap(spacing: 10, runSpacing: 10, children: children);
    }
    return SurfaceBlock(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final entry in children.indexed) ...[
            if (entry.$1 > 0) const Divider(indent: 54, height: 1),
            entry.$2,
          ],
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (AppVisualStyle.glass(context)) {
      return ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
    }
    return SizedBox(
      width: 150,
      child: SurfaceBlock(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 16),
            child: Row(
              children: [
                Icon(icon),
                const SizedBox(width: 9),
                Flexible(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
