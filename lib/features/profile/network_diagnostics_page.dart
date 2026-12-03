import 'dart:async';
import 'package:flutter/material.dart';
import '../../app/visual_style.dart';
import '../../widgets/glass_page_bar.dart';
import '../../widgets/settings_surface.dart';
import '../../core/diagnostics/network_diagnostics.dart';
import '../../core/localization/app_localizations.dart';
import '../../widgets/common.dart';

class NetworkDiagnosticsPage extends StatefulWidget {
  const NetworkDiagnosticsPage({
    super.key,
    this.createService = NetworkDiagnosticsService.new,
  });

  final NetworkDiagnosticsService Function() createService;
  @override
  State<NetworkDiagnosticsPage> createState() => _NetworkDiagnosticsPageState();
}

class _NetworkDiagnosticsPageState extends State<NetworkDiagnosticsPage> {
  NetworkDiagnosticsService? _service;
  final Map<String, List<ComposeNetworkSample>> _samples = {};
  bool _busy = false;
  DateTime? _completedAt;
  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  @override
  void dispose() {
    _service?.close();
    super.dispose();
  }

  Future<void> _run() async {
    if (_busy) return;
    _service?.close();
    final service = _service = widget.createService();
    final budget = Stopwatch()..start();
    setState(() {
      _busy = true;
      _samples.clear();
      _completedAt = null;
    });
    for (var attempt = 0; attempt < 3; attempt++) {
      for (final endpoint in NetworkDiagnosticsService.endpoints.entries) {
        if (budget.elapsed > const Duration(seconds: 60)) break;
        final result = await service.sample(endpoint.key, endpoint.value);
        if (!mounted || !identical(service, _service)) return;
        setState(
          () => _samples.putIfAbsent(endpoint.key, () => []).add(result),
        );
      }
    }
    if (mounted && identical(service, _service)) {
      setState(() {
        _busy = false;
        _completedAt = DateTime.now();
      });
    }
  }

  void _cancel() {
    _service?.close();
    _service = null;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final endpoints = NetworkDiagnosticsService.endpoints;
    const displayOrder = [
      ('Bangumi Web', 'networkWeb', Icons.language_rounded),
      ('Image CDN', 'networkImageCdn', Icons.image_outlined),
      ('Bangumi API', 'networkApi', Icons.code_rounded),
      ('GitHub', 'networkUpdates', Icons.system_update_outlined),
    ];
    final tested =
        endpoints.keys
            .where((name) => _samples[name]?.isNotEmpty ?? false)
            .length;
    final healthy =
        endpoints.keys.where((name) {
          final samples = _samples[name];
          return samples != null &&
              samples.isNotEmpty &&
              samples.every(
                (sample) => sample.error == null && sample.totalMs != null,
              );
        }).length;
    final lastRun = _completedAt;
    final allHealthy = healthy == endpoints.length;
    final resultColor =
        allHealthy ? _healthyColor(theme.colorScheme) : theme.colorScheme.error;
    final labels = MaterialLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: AppVisualStyle.glass(context),
      appBar: GlassPageBar(
        raised: true,
        title: Text(s.t('networkDiagnostics')),
      ),
      bottomNavigationBar: SettingsFooter(
        maxWidth: 760,
        child: OutlinedButton.icon(
          onPressed: _busy ? _cancel : _run,
          style: OutlinedButton.styleFrom(
            backgroundColor: theme.colorScheme.surfaceContainerLowest,
            foregroundColor: theme.colorScheme.primary,
            shape: const StadiumBorder(),
            side: BorderSide(color: theme.dividerColor),
            minimumSize: const Size(44, 48),
          ),
          icon: Icon(_busy ? Icons.close_rounded : Icons.refresh_rounded),
          label: Text(s.t(_busy ? 'cancel' : 'networkRun')),
        ),
      ),
      body: ContentFrame(
        maxWidth: 760,
        child: ListView(
          padding: GlassPageBar.scrollPadding(
            context,
            const EdgeInsets.all(20),
          ),
          children: [
            Text(s.t('networkExplanation'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            if (_busy) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 10),
            ],
            SettingsPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, entry) in displayOrder.indexed) ...[
                    if (i > 0)
                      const Divider(height: 1, indent: 54, endIndent: 16),
                    _EndpointRow(
                      label: s.t(entry.$2),
                      host: endpoints[entry.$1]!.host,
                      icon: entry.$3,
                      samples: _samples[entry.$1] ?? const [],
                    ),
                  ],
                ],
              ),
            ),
            if (lastRun != null) ...[
              const SizedBox(height: 16),
              SettingsPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(Icons.terminal_rounded),
                        Text(
                          s.t('networkResult'),
                          style: theme.textTheme.titleMedium,
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: resultColor.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              s.t(
                                allHealthy ? 'networkHealthy' : 'networkCheck',
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: resultColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s
                          .t(
                            healthy == endpoints.length
                                ? 'networkAllHealthy'
                                : 'networkSummary',
                          )
                          .replaceFirst(
                            '{healthy}',
                            labels.formatDecimal(healthy),
                          )
                          .replaceFirst(
                            '{tested}',
                            labels.formatDecimal(tested),
                          )
                          .replaceFirst(
                            '{total}',
                            labels.formatDecimal(endpoints.length),
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${s.t('networkLastRun')} · ${labels.formatMediumDate(lastRun)} ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(lastRun))}',
                      style: theme.textTheme.bodySmall,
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

class _EndpointRow extends StatelessWidget {
  const _EndpointRow({
    required this.label,
    required this.host,
    required this.icon,
    required this.samples,
  });

  final String label;
  final String host;
  final IconData icon;
  final List<ComposeNetworkSample> samples;

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final times = [
      for (final sample in samples)
        if (sample.error == null && sample.totalMs != null) sample.totalMs!,
    ]..sort();
    final healthy = samples.isNotEmpty && times.length == samples.length;
    final status =
        samples.isEmpty
            ? colors.onSurfaceVariant
            : healthy
            ? _healthyColor(colors)
            : colors.error;
    final median = times.isEmpty ? '—' : '${times[times.length ~/ 2]} ms';
    final compact = MediaQuery.textScalerOf(context).scale(14) < 19;
    final statusLine = Wrap(
      alignment: compact ? WrapAlignment.end : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        if (samples.isNotEmpty)
          Icon(
            healthy ? Icons.check_circle_rounded : Icons.error_outline,
            color: status,
            size: 15,
          ),
        Text(
          s.t(
            samples.isEmpty
                ? 'networkPending'
                : healthy
                ? 'networkHealthy'
                : 'networkCheck',
          ),
          style: theme.textTheme.labelMedium?.copyWith(color: status),
        ),
        if (times.isNotEmpty)
          Text(
            median,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
    final hostLabel = Text(host, style: theme.textTheme.bodySmall);
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedAlignment: AlignmentDirectional.centerStart.resolve(
        Directionality.of(context),
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      leading: Icon(icon, color: colors.onSurface),
      title: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
          if (compact) ...[
            const SizedBox(width: 8),
            Flexible(child: statusLine),
          ],
        ],
      ),
      subtitle:
          compact
              ? hostLabel
              : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [hostLabel, statusLine],
              ),
      children: [
        if (samples.isEmpty)
          Text(s.t('networkPending'))
        else ...[
          Text(
            '${s.t('networkSamples')} · ${samples.first.totalMs ?? '—'} / $median',
          ),
          for (final (index, sample) in samples.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '#${index + 1} · ${sample.error == null ? [if (sample.headersMs != null) "${s.t('networkHeaders')} ${sample.headersMs} ms", "${s.t('networkTotal')} ${sample.totalMs} ms"].join(' · ') : s.t(sample.error!)}',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}

Color _healthyColor(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
        ? const Color(0xFF89D7A7)
        : const Color(0xFF216C44);
