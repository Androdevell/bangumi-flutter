import 'dart:async';
import 'package:flutter/material.dart';
import '../../../app/visual_style.dart';
import '../../../widgets/glass_page_bar.dart';
import '../../../widgets/settings_surface.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../domain/models/cache_usage.dart';
import '../../../widgets/common.dart';
import 'cache_controller.dart';

String formatCacheBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class CacheManagementPage extends StatefulWidget {
  const CacheManagementPage({super.key, required this.service});
  final CacheMaintenance service;
  @override
  State<CacheManagementPage> createState() => _CacheManagementPageState();
}

class _CacheManagementPageState extends State<CacheManagementPage> {
  late final _controller = CacheController(widget.service);
  @override
  void initState() {
    super.initState();
    unawaited(_controller.dispatch(const LoadCacheUsage()));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _clear(Set<CacheCategory> categories) async {
    final s = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(s.t('cacheConfirm')),
            content: SingleChildScrollView(
              child: Text(
                '${categories.map((e) => s.t('cacheTitle_${e.name}')).join('、')}\n\n${s.t('cachePreserved')}',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(s.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(s.t('clearCache')),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.clear(categories);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final busy = state.loading || state.clearing;
        final available =
            state.usage
                .where((e) => !e.unavailable)
                .map((e) => e.category)
                .toList();
        final allSelected =
            available.isNotEmpty && available.every(state.selected.contains);
        final stored =
            state.usage
                .where(
                  (item) =>
                      item.category != CacheCategory.memory &&
                      !item.unavailable,
                )
                .toList();
        final disk = stored.fold(0, (sum, item) => sum + item.bytes);
        final clearEnabled = !busy && state.selected.isNotEmpty;
        final selectedBytes = state.usage
            .where(
              (e) =>
                  state.selected.contains(e.category) &&
                  e.category != CacheCategory.memory,
            )
            .fold(0, (sum, e) => sum + e.reclaimableBytes);
        final memoryBytes = state.usage
            .where(
              (e) =>
                  e.category == CacheCategory.memory &&
                  state.selected.contains(e.category),
            )
            .fold(0, (sum, e) => sum + e.bytes);
        final amounts = [
          formatCacheBytes(selectedBytes),
          if (memoryBytes > 0)
            '${s.t('cacheMemoryReclaim')} ${formatCacheBytes(memoryBytes)}',
        ];
        return Scaffold(
          extendBodyBehindAppBar: AppVisualStyle.glass(context),
          appBar: GlassPageBar(
            raised: true,
            title: Text(s.t('cacheManagement')),
            actions: [
              IconButton(
                key: const ValueKey('cache-refresh'),
                tooltip: s.t('refresh'),
                onPressed:
                    busy
                        ? null
                        : () => _controller.dispatch(const LoadCacheUsage()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          bottomNavigationBar: SettingsFooter(
            maxWidth: 840,
            enabled: clearEnabled,
            note:
                state.selected.isEmpty
                    ? null
                    : Text(
                      [
                        s
                            .t('cacheSelectedCount')
                            .replaceFirst(
                              '{count}',
                              MaterialLocalizations.of(
                                context,
                              ).formatDecimal(state.selected.length),
                            ),
                        ...amounts,
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
            child: FilledButton(
              key: const ValueKey('cache-clear-selected'),
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: clearEnabled ? () => _clear(state.selected) : null,
              child: Text(
                s.t(state.clearing ? 'cacheClearing' : 'cacheClearSelected'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          body: ContentFrame(
            maxWidth: 840,
            child: ListView(
              padding: GlassPageBar.scrollPadding(
                context,
                const EdgeInsets.all(20),
              ),
              children: [
                Text(
                  s.t('cacheManagementHint'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                _CacheUsageSummary(
                  entries: stored.where((item) => item.bytes > 0).toList(),
                  total: disk,
                  loading: state.loading && state.usage.isEmpty,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.t('cacheCategories'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed:
                          busy || available.isEmpty
                              ? null
                              : () {
                                final all = allSelected;
                                for (final category in available) {
                                  unawaited(
                                    _controller.dispatch(
                                      SelectCacheCategory(category, !all),
                                    ),
                                  );
                                }
                              },
                      child: Text(
                        s.t(allSelected ? 'cacheSelectNone' : 'cacheSelectAll'),
                      ),
                    ),
                  ],
                ),
                if (busy) const LinearProgressIndicator(),
                if (state.failed) Text(s.t('cacheReadFailed')),
                if (state.result case final result?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      [
                        s.t(
                          result.failed.isEmpty && result.busy.isEmpty
                              ? 'cacheManagementDone'
                              : 'cachePartial',
                        ),
                        '${s.t('cacheReduction')}: ${formatCacheBytes(state.diskReduction)}',
                        if (result.busy.isNotEmpty)
                          '${s.t('cacheRetained')}: ${result.busy.map((e) => s.t('cacheTitle_${e.name}')).join('、')}',
                        if (result.failed.isNotEmpty)
                          '${s.t('cacheFailedItems')}: ${result.failed.map((e) => s.t('cacheTitle_${e.name}')).join('、')}',
                      ].join('\n'),
                    ),
                  ),
                if (state.usage.isNotEmpty)
                  SettingsPanel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (index, usage) in state.usage.indexed) ...[
                          if (index > 0)
                            const Divider(height: 1, indent: 56, endIndent: 16),
                          _CacheCategoryRow(
                            key: ValueKey(usage.category),
                            usage: usage,
                            selected: state.selected.contains(usage.category),
                            onSelected:
                                busy || usage.unavailable
                                    ? null
                                    : (value) => _controller.dispatch(
                                      SelectCacheCategory(
                                        usage.category,
                                        value ?? false,
                                      ),
                                    ),
                            onClear:
                                busy || usage.unavailable
                                    ? null
                                    : () => _clear({usage.category}),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Text(s.t('cacheRebuildHint')),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CacheUsageSummary extends StatelessWidget {
  const _CacheUsageSummary({
    required this.entries,
    required this.total,
    required this.loading,
  });

  final List<ComposeCacheUsage> entries;
  final int total;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppLocalizations.of(context);
    return SettingsPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.t('cacheDiskUsage'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                fit: FlexFit.tight,
                child: Text(
                  loading ? '—' : formatCacheBytes(total),
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (entries.isEmpty)
                    Expanded(
                      child: ColoredBox(
                        color: theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  for (final item in entries)
                    Expanded(
                      flex: (item.bytes / total * 1000).round().clamp(1, 1000),
                      child: ColoredBox(
                        color: _cacheColor(theme.colorScheme, item.category),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (entries.isNotEmpty) const SizedBox(height: 12),
          for (final item in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _cacheColor(theme.colorScheme, item.category),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      s.t('cacheTitle_${item.category.name}'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    fit: FlexFit.tight,
                    child: Text(
                      formatCacheBytes(item.bytes),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(s.t('cachePreserved'), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

Color _cacheColor(ColorScheme scheme, CacheCategory category) =>
    Color.lerp(
      scheme.primary,
      scheme.primaryContainer,
      category.index / CacheCategory.values.length,
    )!;

class _CacheCategoryRow extends StatelessWidget {
  const _CacheCategoryRow({
    super.key,
    required this.usage,
    required this.selected,
    required this.onSelected,
    required this.onClear,
  });

  final ComposeCacheUsage usage;
  final bool selected;
  final ValueChanged<bool?>? onSelected;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = s.t('cacheTitle_${usage.category.name}');
    final amount =
        usage.unavailable
            ? s.t('cacheUnavailable')
            : formatCacheBytes(usage.bytes);
    final compact = MediaQuery.textScalerOf(context).scale(14) < 19;
    final icon = switch (usage.category) {
      CacheCategory.images => Icons.photo_library_outlined,
      CacheCategory.publicData => Icons.library_books_outlined,
      CacheCategory.memory => Icons.memory_rounded,
      CacheCategory.temporary => Icons.folder_outlined,
      CacheCategory.updates => Icons.system_update_outlined,
      CacheCategory.diagnostics => Icons.monitor_heart_outlined,
    };
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsetsDirectional.only(start: 6, end: 14),
      childrenPadding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 10),
      expandedAlignment: AlignmentDirectional.centerStart.resolve(
        Directionality.of(context),
      ),
      leading: Checkbox(
        key: ValueKey('cache-select-${usage.category.name}'),
        semanticLabel: title,
        shape: const CircleBorder(),
        value: selected,
        onChanged: onSelected,
      ),
      title: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 21),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
          if (compact) ...[
            const SizedBox(width: 8),
            Flexible(
              fit: FlexFit.tight,
              child: Text(
                amount,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
      subtitle: compact ? null : Text(amount, style: theme.textTheme.bodySmall),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.t('cacheDescription_${usage.category.name}'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${usage.files} ${s.t(usage.category == CacheCategory.memory ? 'cacheMemoryItems' : 'cacheFiles')}',
            ),
            if (usage.protectedFiles > 0)
              Text(
                '${s.t('cacheProtected')}: ${usage.protectedFiles} (${formatCacheBytes(usage.protectedBytes)})',
              ),
            TextButton(
              key: ValueKey('cache-clear-${usage.category.name}'),
              onPressed: onClear,
              child: Text(s.t('clearCache')),
            ),
          ],
        ),
      ],
    );
  }
}
