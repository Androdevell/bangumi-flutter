import 'package:flutter/material.dart';
import '../../core/community_models.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/subject_detail_models.dart';
import '../../data/bangumi_repository.dart';
import '../../domain/use_cases/comment_submit_use_case.dart';
import '../community/comment_reading_page.dart';
import '../../widgets/bangumi_rich_text.dart';
import 'episode_heading.dart';

@immutable
class ComposeEpisodeDiscussion {
  const ComposeEpisodeDiscussion(
    this.episode,
    this.comments,
    this.metadataError,
  );
  final SubjectEpisode episode;
  final List<CommunityReply> comments;
  final Object? metadataError;
}

class EpisodeCommentsPage extends StatelessWidget {
  const EpisodeCommentsPage({
    super.key,
    required this.episode,
    required this.repository,
  });
  final SubjectEpisode episode;
  final BangumiRepository repository;
  Future<ComposeEpisodeDiscussion> _load() async {
    Object? metadataError;
    final metadata =
        repository is EpisodeMetadataRepository
            ? (repository as EpisodeMetadataRepository)
                .fetchEpisode(episode.id)
                .catchError((Object e) {
                  metadataError = e;
                  return episode;
                })
            : Future.value(episode);
    final comments = repository.fetchEpisodeComments(episode.id);
    final results = await Future.wait<Object>([metadata, comments]);
    return ComposeEpisodeDiscussion(
      results[0] as SubjectEpisode,
      List.unmodifiable(results[1] as List<CommunityReply>),
      metadataError,
    );
  }

  @override
  Widget build(BuildContext context) =>
      CommentReadingPage<ComposeEpisodeDiscussion>(
        key: ValueKey('episode-comments:${episode.id}'),
        repository: repository,
        title: AppLocalizations.of(context).t('episodeDiscussion'),
        target: ComposeCommentTarget.episode(episode.id, episode.title),
        load: _load,
        items: (data) => data.comments,
        sortable: true,
        onReact:
            (item, value) =>
                repository.setEpisodeCommentReaction(item.id, value),
        header: (data) {
          final ep = data.episode;
          final theme = Theme.of(context);
          final strings = AppLocalizations.of(context);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EpisodeHeading(episode: ep),
                    if (data.metadataError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        strings.t('episodeMetadataFailed'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                    if (ep.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      BangumiRichText(ep.description),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
}
