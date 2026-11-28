import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../app/visual_style.dart';
import '../core/network/app_image_cache.dart';

/// 从条目本身的封面延展色彩，文字一侧始终保留足够的底色。
class ArtworkHeader extends StatelessWidget {
  const ArtworkHeader({super.key, required this.imageUrl, required this.child});
  final String imageUrl;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!AppVisualStyle.glass(context) ||
        imageUrl.isEmpty ||
        MediaQuery.highContrastOf(context)) {
      return child;
    }
    final surface = Theme.of(context).colorScheme.surface;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: ClipRect(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                cacheManager: AppImageCache.manager,
                memCacheWidth: 640,
                fit: BoxFit.cover,
                alignment: const Alignment(.35, -.45),
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  surface,
                  surface.withValues(alpha: .94),
                  surface.withValues(alpha: .76),
                ],
                stops: const [0, .50, 1],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
