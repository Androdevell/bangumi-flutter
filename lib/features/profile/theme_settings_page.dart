import '../../core/settings/app_icon_service.dart';
import '../../app/visual_style.dart';
import '../../widgets/glass_page_bar.dart';
import '../../widgets/settings_surface.dart';
import '../../core/media/safe_image_thumbnail.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../../app/theme_controller.dart';
import '../../app/app_theme.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/settings/theme_preferences.dart';
import '../../widgets/common.dart';
import '../../app/app_motion.dart';
import '../../widgets/theme_color_palette.dart';
import '../../widgets/interface_style_picker.dart';
import '../../widgets/liquid_glass.dart';

class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({
    super.key,
    required this.controller,
    this.onChooseAppIcon,
    this.onReduceMotionChanged,
  });
  final ThemeController controller;
  final VoidCallback? onChooseAppIcon;
  final ValueChanged<bool>? onReduceMotionChanged;
  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  late ComposeThemePreferences _draft = widget.controller.settings;
  late final _hex = TextEditingController(
    text: _draft.seed.toARGB32().toRadixString(16).substring(2).toUpperCase(),
  );
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _select(ComposeThemePreferences value) => setState(() {
    _draft = value;
    _error = null;
    _hex.text =
        value.seed.toARGB32().toRadixString(16).substring(2).toUpperCase();
  });
  Future<void> _image() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'Images',
            extensions: ['png', 'jpg', 'jpeg', 'webp'],
            uniformTypeIdentifiers: [
              'public.png',
              'public.jpeg',
              'org.webmproject.webp',
            ],
          ),
        ],
      );
      if (file == null) return;
      if (await file.length() > 20 * 1024 * 1024) throw const FormatException();
      final scheme = await ColorScheme.fromImageProvider(
        provider: MemoryImage(
          await safeImageThumbnail(await file.readAsBytes()),
        ),
      );
      if (mounted) {
        _select(
          _draft.copyWith(source: ThemeColorSource.image, seed: scheme.primary),
        );
      }
    } on Object {
      if (mounted) setState(() => _error = 'themeInvalid');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apply() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.controller.apply(_draft);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).t('themeSaved'))),
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _error = 'operationFailed');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('operationFailed')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedWhite = _draft.mode == ThemeMode.light && _draft.pureWhite;
    final previewSeed =
        _draft.source == ThemeColorSource.preset && _draft.preset == 'sakura'
            ? null
            : _draft.seed;
    final preview =
        (_draft.mode == ThemeMode.dark ||
                (_draft.mode == ThemeMode.system &&
                    Theme.of(context).brightness == Brightness.dark))
            ? AppTheme.dark(seed: previewSeed, style: _draft.style)
            : AppTheme.light(
              seed: previewSeed,
              style: _draft.style,
              pureWhite: _draft.pureWhite,
            );
    final current = Theme.of(context);
    return Theme(
      data:
          selectedWhite || AppVisualStyle.usesPureWhite(context)
              ? preview
              : current,
      child: Builder(builder: (context) => _buildSettings(context, preview)),
    );
  }

  Widget _buildSettings(BuildContext context, ThemeData preview) {
    final s = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: AppVisualStyle.glass(context),
      appBar: GlassPageBar(
        raised: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              AppIconService.previewAsset(context),
              width: 24,
              height: 24,
              cacheWidth: 72,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Bangumi',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SettingsFooter(
        enabled: !_busy && _error != 'themeInvalid',
        child: FilledButton(
          key: const ValueKey('theme-apply'),
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
          onPressed: _busy || _error == 'themeInvalid' ? null : _apply,
          child: Text(s.t('themeApply')),
        ),
      ),
      body: ContentFrame(
        maxWidth: 780,
        child: ListView(
          padding: GlassPageBar.scrollPadding(
            context,
            const EdgeInsets.all(20),
          ),
          children: [
            Text(
              s.t('themeSettingsTitle'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 5),
            Text(
              s.t('themeSettingsIntro'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            SettingsPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('themeAppearance'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 395),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (mode, pureWhite, label) in [
                          (ThemeMode.light, false, 'themeLight'),
                          (ThemeMode.light, true, 'themePureWhite'),
                          (ThemeMode.dark, false, 'themeDark'),
                          (ThemeMode.system, false, 'themeAuto'),
                        ])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: _AppearanceOption(
                                mode: mode,
                                label: s.t(label),
                                seed: _draft.seed,
                                pureWhite: pureWhite,
                                selected:
                                    _draft.mode == mode &&
                                    (mode != ThemeMode.light ||
                                        _draft.pureWhite == pureWhite),
                                onTap:
                                    _busy
                                        ? null
                                        : () => _select(
                                          _draft.copyWith(
                                            mode: mode,
                                            pureWhite: pureWhite,
                                          ),
                                        ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SettingsPanel(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(
                      s.t('themeAccent'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Wrap(
                      spacing: 2,
                      runSpacing: 1,
                      children: [
                        for (final key in [
                          'sakura',
                          'graphite',
                          'peach',
                          'gold',
                          'forest',
                          'ocean',
                          'iris',
                        ])
                          _AccentSwatch(
                            color:
                                key == 'sakura'
                                    ? const Color(0xFFA83058)
                                    : themePresets[key]!,
                            label: s.t('theme_$key'),
                            selected:
                                _draft.source == ThemeColorSource.preset &&
                                _draft.preset == key,
                            onTap:
                                _busy
                                    ? null
                                    : () => _select(
                                      _draft.copyWith(
                                        source: ThemeColorSource.preset,
                                        preset: key,
                                        seed: themePresets[key],
                                      ),
                                    ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.onChooseAppIcon != null) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.palette_outlined),
                      title: Text(s.t('appIcon')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onChooseAppIcon,
                    ),
                  ],
                  if (widget.onReduceMotionChanged != null) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.auto_awesome_outlined),
                      title: Text(s.t('themeMotion')),
                      subtitle: Text(s.t('themeMotionHint')),
                      value: !AppMotionPolicy.reduce(context),
                      onChanged:
                          MediaQuery.disableAnimationsOf(context)
                              ? null
                              : (enabled) =>
                                  widget.onReduceMotionChanged!(!enabled),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              s.t('interfaceStyle'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            InterfaceStylePicker(
              value: _draft.style,
              seed: _draft.seed,
              onChanged:
                  _busy
                      ? null
                      : (style) => _select(_draft.copyWith(style: style)),
            ),
            const SizedBox(height: 10),
            Text(
              s.t('styleApplyHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              s.t('glassAccessibilityHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            SwitchListTile(
              title: Text(s.t('themeSystem')),
              subtitle: Text(
                '${s.t('themeSystemHint')}\n${s.t('themeFallback')}',
              ),
              value: _draft.source == ThemeColorSource.system,
              onChanged:
                  _busy
                      ? null
                      : (v) => _select(
                        _draft.copyWith(
                          source:
                              v
                                  ? ThemeColorSource.system
                                  : ThemeColorSource.preset,
                        ),
                      ),
            ),
            const SizedBox(height: 20),
            Text(
              s.t('themeCustom'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            ThemeColorPalette(
              color: _draft.seed,
              onChanged:
                  _busy
                      ? null
                      : (color) => _select(
                        _draft.copyWith(
                          source: ThemeColorSource.custom,
                          seed: color,
                        ),
                      ),
            ),
            const SizedBox(height: 20),
            TextField(
              key: const ValueKey('theme-seed-hex'),
              controller: _hex,
              enabled: !_busy,
              maxLength: 7,
              decoration: InputDecoration(
                labelText: s.t('themeSeed'),
                prefixIcon: const Icon(Icons.palette_outlined),
              ),
              onChanged: (v) {
                final raw = v.replaceFirst('#', '');
                if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(raw)) {
                  setState(() => _error = 'themeInvalid');
                  return;
                }
                setState(() {
                  _draft = _draft.copyWith(
                    source: ThemeColorSource.custom,
                    seed: Color(int.parse('FF$raw', radix: 16)),
                  );
                  _error = null;
                });
              },
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _image,
              icon: const Icon(Icons.image_outlined),
              label: Text(s.t('themeImage')),
            ),
            Text(
              s.t('themeImageHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            Theme(
              data: preview,
              child: Builder(
                builder:
                    (context) => AppGlassBackground(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: AdaptiveCard(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  s.t('themePreview'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 14),
                                FilledButton(
                                  onPressed:
                                      _busy || _error == 'themeInvalid'
                                          ? null
                                          : _apply,
                                  child: Text(s.t('themeApply')),
                                ),
                                const LinearProgressIndicator(value: .6),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
            if (_error != null)
              Text(
                s.t(_error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 18),
            TextButton(
              onPressed:
                  _busy ? null : () => _select(const ComposeThemePreferences()),
              child: Text(s.t('themeReset')),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption({
    required this.mode,
    required this.pureWhite,
    required this.label,
    required this.seed,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final bool pureWhite;
  final String label;
  final Color seed;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey(
          pureWhite ? 'theme-mode-pure-white' : 'theme-mode-${mode.name}',
        ),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: .68,
              child: SettingsShadow(
                radius: 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (mode != ThemeMode.dark)
                        Expanded(
                          child: _AppearancePreview(
                            seed: seed,
                            dark: false,
                            pureWhite: pureWhite,
                          ),
                        ),
                      if (mode == ThemeMode.system) const SizedBox(width: 2),
                      if (mode != ThemeMode.light)
                        Expanded(
                          child: _AppearancePreview(seed: seed, dark: true),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 17,
              color:
                  selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearancePreview extends StatelessWidget {
  const _AppearancePreview({
    required this.seed,
    required this.dark,
    this.pureWhite = false,
  });

  final Color seed;
  final bool dark;
  final bool pureWhite;

  @override
  Widget build(BuildContext context) {
    final palette = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    if (pureWhite) {
      return ColoredBox(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SizedBox(
                  width: 17,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SettingsShadow(
                      radius: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE8E8EB)),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return ColoredBox(
      color: palette.surfaceContainerHigh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                dark ? const Color(0xAC101A38) : Colors.transparent,
                BlendMode.srcATop,
              ),
              child: Image.asset(
                'assets/branding/discover_spring.png',
                fit: BoxFit.cover,
                cacheWidth: 380,
                alignment: const Alignment(.70, .1),
                excludeFromSemantics: true,
              ),
            ),
          ),
          for (final fraction in [.84, .67, .76])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: fraction,
                      heightFactor: .40,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.outlineVariant,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ink = color.computeLuminance() > .38 ? Colors.black : Colors.white;
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 22,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: CircleAvatar(
                radius: 15,
                backgroundColor: color,
                child:
                    selected ? Icon(Icons.check, color: ink, size: 18) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
