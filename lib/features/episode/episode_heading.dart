import 'package:flutter/material.dart';

import '../../core/episode_types.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/subject_detail_models.dart';

class EpisodeHeading extends StatelessWidget {
  const EpisodeHeading({super.key, required this.episode, this.status});

  final SubjectEpisode episode;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context);
    final number = episode.sort.toString().replaceAll(RegExp(r'\.0$'), '');
    final caption = [
      if (episode.airdate.isNotEmpty) episode.airdate,
      if (episode.duration.isNotEmpty) episode.duration,
      if (status != null) status!,
    ].join(' · ');
    final label =
        episode.type == EpisodeKind.main
            ? strings.t('episodeNumber').replaceAll('{number}', number)
            : 'SP $number';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (episode.title.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(episode.title, style: theme.textTheme.titleLarge),
        ],
        if (episode.name.isNotEmpty && episode.name != episode.title)
          Text(
            episode.name,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
