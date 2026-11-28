import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../core/community_models.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/network/app_image_cache.dart';
import '../../widgets/bangumi_rich_text.dart';
import 'reaction_picker.dart';

class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({
    super.key,
    required this.user,
    this.onTap,
    this.radius = 20,
  });

  final CommunityUser user;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      backgroundImage:
          user.avatarUrl.isEmpty
              ? null
              : CachedNetworkImageProvider(
                user.avatarUrl,
                cacheManager: AppImageCache.manager,
                maxWidth:
                    (radius * 2 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
              ),
      child:
          user.avatarUrl.isEmpty
              ? const Icon(Icons.person_outline_rounded)
              : null,
    );
    return onTap == null
        ? avatar
        : Semantics(
          label:
              '${AppLocalizations.of(context).t('viewProfile')} ${user.nickname}',
          button: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(widthFactor: 1, heightFactor: 1, child: avatar),
            ),
          ),
        );
  }
}

class CommunityReplyList extends StatelessWidget {
  const CommunityReplyList({
    super.key,
    required this.items,
    required this.currentUsername,
    required this.onUserTap,
    required this.onLike,
    this.header,
    this.leadingItems = const [],
    this.authorUsername = '',
    this.canReact = true,
    this.showEmptySummary = true,
    this.bottomPadding = 0,
    this.topPadding = 0,
    this.onReply,
  });

  final List<CommunityReply> items;
  final Widget? header;
  final List<Widget> leadingItems;
  final String authorUsername;
  final bool canReact;
  final bool showEmptySummary;
  final double bottomPadding;
  final double topPadding;
  final void Function(CommunityReply root, CommunityReply reply)? onReply;
  final String currentUsername;
  final ValueChanged<String> onUserTap;
  final Future<void> Function(CommunityReply item, String? value) onLike;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: const PageStorageKey('comments-scroll'),
      padding: EdgeInsets.only(top: 8 + topPadding, bottom: 8 + bottomPadding),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: leadingItems.length + items.length + 1,
      separatorBuilder:
          (_, index) =>
              index < leadingItems.length
                  ? const SizedBox.shrink()
                  : const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index < leadingItems.length) return leadingItems[index];
        final slot = index - leadingItems.length;
        return slot == 0
            ? Column(
              children: [
                if (header != null) header!,
                if (items.isNotEmpty || showEmptySummary)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        items.isEmpty
                            ? AppLocalizations.of(context).t('noComments')
                            : '${AppLocalizations.of(context).t('loadedComments')} · ${items.length}',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                  ),
              ],
            )
            : _ReplyTile(
              key: ValueKey('reply:${items[slot - 1].id}:$currentUsername'),
              item: items[slot - 1],
              authorUsername: authorUsername,
              canReact: canReact,
              currentUsername: currentUsername,
              onUserTap: onUserTap,
              onLike: onLike,
              onReply: onReply,
            );
      },
    );
  }
}

class _ReplyTile extends StatefulWidget {
  const _ReplyTile({
    super.key,
    required this.item,
    required this.currentUsername,
    required this.onUserTap,
    required this.onLike,
    required this.authorUsername,
    required this.canReact,
    this.root,
    this.onReply,
    this.depth = 0,
    this.showChildren = true,
  });

  final CommunityReply item;
  final String authorUsername;
  final bool canReact;
  final CommunityReply? root;
  final int depth;
  final bool showChildren;
  final void Function(CommunityReply root, CommunityReply reply)? onReply;
  final String currentUsername;
  final ValueChanged<String> onUserTap;
  final Future<void> Function(CommunityReply item, String? value) onLike;

  @override
  State<_ReplyTile> createState() => _ReplyTileState();
}

class _ReplyTileState extends State<_ReplyTile> {
  late String? _selectedValue = _findSelectedValue();
  late final Map<String, int> _reactions = {
    for (final reaction in widget.item.reactions)
      reaction.value: reaction.count,
  };
  bool _busy = false;
  int _revision = 0;

  @override
  void didUpdateWidget(covariant _ReplyTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item != widget.item ||
        oldWidget.currentUsername != widget.currentUsername) {
      _revision++;
      _selectedValue = _findSelectedValue();
      _reactions
        ..clear()
        ..addAll({
          for (final reaction in widget.item.reactions)
            reaction.value: reaction.count,
        });
    }
  }

  String? _findSelectedValue() {
    for (final reaction in widget.item.reactions) {
      if (reaction.users.contains(widget.currentUsername)) {
        return reaction.value;
      }
    }
    return null;
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final revision = _revision;
    final item = widget.item;
    setState(() => _busy = true);
    try {
      final picked = await showReactionPicker(
        context,
        selectedValue: _selectedValue,
      );
      if (picked == null || !mounted || revision != _revision) return;
      final nextValue = picked.isEmpty ? null : picked;
      await widget.onLike(item, nextValue);
      if (!mounted || revision != _revision) return;
      setState(() {
        if (_selectedValue != null) {
          _reactions[_selectedValue!] = (_reactions[_selectedValue!] ?? 1) - 1;
        }
        if (nextValue != null) {
          _reactions[nextValue] = (_reactions[nextValue] ?? 0) + 1;
        }
        _reactions.removeWhere((_, count) => count <= 0);
        _selectedValue = nextValue;
      });
    } on Object catch (error) {
      if (mounted && revision == _revision) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.depth == 0 ? 16 : 6,
        vertical: widget.depth == 0 ? 16 : 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.isVisible)
            CommentHeader(
              user: item.user,
              date: item.createdAt,
              currentUsername: widget.currentUsername,
              onUserTap: widget.onUserTap,
              authorUsername: widget.authorUsername,
            ),
          const SizedBox(height: 12),
          if (item.isVisible)
            CommentBody(item.content)
          else
            Text(strings.t('commentUnavailable')),
          if (item.truncated)
            Text(
              strings.t('replyLimited'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          if (widget.showChildren && item.replies.isNotEmpty) ...[
            const SizedBox(height: 12),
            NestedReplyPreview(
              items: item.replies,
              onUserTap: widget.onUserTap,
              root: widget.root ?? item,
              currentUsername: widget.currentUsername,
              onLike: widget.onLike,
              onReply: widget.onReply,
              canReact: widget.canReact,
              depth: widget.depth + 1,
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: ReactionSummary(reactions: _reactions)),
              if (widget.onReply != null &&
                  item.isVisible &&
                  (widget.root?.isVisible ?? true))
                IconButton(
                  tooltip: strings.t('reply'),
                  onPressed: () => widget.onReply!(widget.root ?? item, item),
                  icon: const Icon(Icons.reply_rounded, size: 20),
                ),
              if (widget.canReact && item.isVisible)
                IconButton(
                  tooltip: strings.t(
                    _selectedValue == null ? 'react' : 'changeReaction',
                  ),
                  onPressed:
                      widget.currentUsername.isEmpty || _busy ? null : _toggle,
                  icon:
                      _selectedValue == null
                          ? const Icon(Icons.add_reaction_outlined, size: 20)
                          : BangumiReactionImage(
                            value: _selectedValue!,
                            size: 21,
                          ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class CommentHeader extends StatelessWidget {
  const CommentHeader({
    super.key,
    required this.user,
    required this.date,
    required this.currentUsername,
    required this.onUserTap,
    this.authorUsername = '',
  });
  final CommunityUser user;
  final DateTime? date;
  final String currentUsername, authorUsername;
  final ValueChanged<String> onUserTap;
  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final local = date?.toLocal();
    final material = MaterialLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommunityAvatar(
          user: user,
          radius: 18,
          onTap: user.username.isEmpty ? null : () => onUserTap(user.username),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap:
                    user.username.isEmpty
                        ? null
                        : () => onUserTap(user.username),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    user.nickname,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (local != null)
                    Tooltip(
                      message: local.toString(),
                      child: Text(
                        '${material.formatCompactDate(local)} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (user.username.isNotEmpty &&
                      user.username == authorUsername)
                    Text(
                      strings.t('author'),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  if (user.username.isNotEmpty &&
                      user.username == currentUsername)
                    Text(
                      strings.t('you'),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CommentBody extends StatefulWidget {
  const CommentBody(this.content, {super.key});
  final String content;
  @override
  State<CommentBody> createState() => _CommentBodyState();
}

class _CommentBodyState extends State<CommentBody> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      BangumiRichText(
        widget.content,
        maxLines: !_expanded && widget.content.length > 700 ? 10 : null,
        overflow: TextOverflow.clip,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55),
      ),
      if (widget.content.length > 700)
        TextButton(
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Text(
            AppLocalizations.of(context).t(_expanded ? 'collapse' : 'expand'),
          ),
        ),
    ],
  );
}

class NestedReplyPreview extends StatefulWidget {
  const NestedReplyPreview({
    super.key,
    required this.items,
    required this.onUserTap,
    this.root,
    this.currentUsername = '',
    this.onLike,
    this.onReply,
    this.canReact = false,
    this.depth = 1,
  });
  final List<CommunityReply> items;
  final ValueChanged<String> onUserTap;
  final CommunityReply? root;
  final String currentUsername;
  final bool canReact;
  final int depth;
  final Future<void> Function(CommunityReply, String?)? onLike;
  final void Function(CommunityReply, CommunityReply)? onReply;
  @override
  State<NestedReplyPreview> createState() => _NestedReplyPreviewState();
}

class _NestedReplyPreviewState extends State<NestedReplyPreview> {
  int _visible = 3;
  late List<CommunityReply> _items = _resolve();
  List<CommunityReply> _resolve() =>
      widget.depth >= 2 ? _flatten(widget.items) : widget.items;
  @override
  void didUpdateWidget(covariant NestedReplyPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.items, widget.items) ||
        oldWidget.depth != widget.depth) {
      _items = _resolve();
    }
  }

  List<CommunityReply> _flatten(List<CommunityReply> roots) {
    final pending = roots.reversed.toList();
    final result = <CommunityReply>[];
    while (pending.isNotEmpty) {
      final item = pending.removeLast();
      result.add(item);
      pending.addAll(item.replies.reversed);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final reply in items.take(_visible))
            _ReplyTile(
              key: ValueKey('nested:${reply.id}:${widget.currentUsername}'),
              item: reply,
              root: widget.root,
              currentUsername: widget.currentUsername,
              onUserTap: widget.onUserTap,
              onLike: widget.onLike ?? (_, __) async {},
              authorUsername: '',
              canReact: widget.canReact && widget.onLike != null,
              onReply: widget.onReply,
              depth: widget.depth,
              showChildren: widget.depth < 2,
            ),
          if (items.length > 3)
            TextButton(
              onPressed:
                  () => setState(
                    () =>
                        _visible = _visible >= items.length ? 3 : _visible + 20,
                  ),
              child: Text(
                AppLocalizations.of(
                  context,
                ).t(_visible >= items.length ? 'collapse' : 'showMoreReplies'),
              ),
            ),
        ],
      ),
    );
  }
}
