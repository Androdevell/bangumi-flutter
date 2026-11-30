import 'dart:async';
import 'package:flutter/material.dart';
import '../../../app/visual_style.dart';
import '../../../widgets/glass_page_bar.dart';
import '../../../widgets/settings_surface.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../domain/models/privacy_settings.dart';
import '../../../domain/repositories/privacy_repository.dart';
import '../../../widgets/common.dart';
import '../../../widgets/settings_choice.dart';
import 'privacy_controller.dart';

class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key, required this.repository, this.onRevalidate});
  final PrivacyRepository repository;
  final Future<bool> Function()? onRevalidate;
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  late final _controller = PrivacyController(widget.repository);
  bool _allowPop = false;
  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<bool> _discard() async {
    if (_controller.editCount == 0) return true;
    final s = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                content: Text(s.t('discardEdits')),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(s.t('cancel')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(s.t('confirm')),
                  ),
                ],
              ),
        ) ==
        true;
  }

  Future<void> _reload() async {
    if (!await _discard() || !mounted) return;
    if (_controller.error case ApiException(
      message: 'profileWebLoginRequired',
    )) {
      if (widget.onRevalidate != null) {
        if (!await widget.onRevalidate!() || !mounted) return;
        await _controller.load();
        return;
      }
    }
    await _controller.load();
  }

  Future<void> _save() async {
    if (await _controller.save() && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('privacySaved'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final error = _controller.error;
        return PopScope(
          canPop:
              _allowPop || (!_controller.busy && _controller.editCount == 0),
          onPopInvokedWithResult: (popped, _) async {
            if (popped || _controller.busy) return;
            if (await _discard() && mounted) {
              setState(() => _allowPop = true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) Navigator.pop(context);
              });
            }
          },
          child: Scaffold(
            extendBodyBehindAppBar: AppVisualStyle.glass(context),
            appBar: GlassPageBar(
              raised: true,
              glassActions: false,
              title: Text(s.t('privacy')),
              actions: [
                SettingsShadow(
                  radius: 24,
                  enabled: _controller.canSave,
                  child: FilledButton(
                    key: const ValueKey('privacy-save'),
                    style: FilledButton.styleFrom(
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _controller.canSave ? _save : null,
                    child: Text(s.t('save')),
                  ),
                ),
              ],
            ),
            body: ContentFrame(
              maxWidth: 760,
              child: ListView(
                padding: GlassPageBar.scrollPadding(
                  context,
                  const EdgeInsets.all(20),
                ),
                children: [
                  Text(
                    s.t('privacyDescription'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (_controller.editCount > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${s.t('unsavedSettings')} · ${_controller.editCount}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_controller.busy) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                  ],
                  if (error != null) ...[
                    SettingsPanel(
                      child: Text(
                        s.t(_errorKey(error)),
                        key: const ValueKey('privacy-error'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_controller.loaded) ...[
                    _group(
                      context,
                      'privacyContact',
                      PrivacyField.values.take(4).toList(),
                    ),
                    const SizedBox(height: 16),
                    _group(
                      context,
                      'privacyNotifications',
                      PrivacyField.values.skip(4).toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: const ValueKey('privacy-reload'),
                      onPressed: _controller.busy ? null : _reload,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(
                        s.t(
                          error is ApiException &&
                                  error.message == 'profileWebLoginRequired' &&
                                  widget.onRevalidate != null
                              ? 'webRevalidate'
                              : 'privacyReload',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _group(BuildContext context, String label, List<String> fields) {
    final s = AppLocalizations.of(context);
    return SettingsPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Text(
              s.t(label),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final (index, field) in fields.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 54, endIndent: 16),
            SettingsChoiceTile(
              key: ValueKey('privacy-$field-${_controller.values[field]}'),
              grouped: true,
              title: s.t('privacy_$field'),
              value: _controller.values[field]!,
              icon: switch (field) {
                PrivacyField.privateMessage => Icons.mail_outline_rounded,
                PrivacyField.timelineReply => Icons.chat_bubble_outline_rounded,
                PrivacyField.timelineCollectReply =>
                  Icons.bookmark_border_rounded,
                PrivacyField.follow => Icons.person_add_outlined,
                PrivacyField.mentionNotification =>
                  Icons.alternate_email_rounded,
                PrivacyField.commentNotification => Icons.mode_comment_outlined,
                _ => Icons.group_outlined,
              },
              options: {
                for (final value in PrivacyField.options(field))
                  value: s.t('privacy_$value'),
              },
              onChanged:
                  _controller.busy || _controller.uncertain
                      ? null
                      : (value) => _controller.edit(field, value),
            ),
          ],
        ],
      ),
    );
  }

  String _errorKey(Object error) {
    if (error is ApiException &&
        const {
          'privacyInvalid',
          'privacyConflict',
          'privacyUnconfirmed',
          'commentSessionChanged',
          'loginRequired',
          'fieldInvalid',
          'profileWebLoginRequired',
          'profileWebUnavailable',
          'profileTokenMissing',
          'profileRateLimited',
        }.contains(error.message)) {
      return error.message;
    }
    return 'privacyFailed';
  }
}
