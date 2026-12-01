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
    if (!AppVisualStyle.glass(context)) return child;
    // 顶部安全区由页首承接，封面在返回按钮下方仍然连续。
    final insets = MediaQuery.paddingOf(context);
    final compact =
        MediaQuery.sizeOf(context).height < 600 ||
        MediaQuery.textScalerOf(context).scale(16) > 24;
    final showArtwork =
        !AppVisualStyle.usesPureWhite(context) && imageUrl.isNotEmpty;
    final content = Padding(
      padding: EdgeInsets.only(
        top: insets.top + (compact || !showArtwork ? 0 : 32),
      ),
      child: child,
    );
    if (!showArtwork || MediaQuery.highContrastOf(context)) return content;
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
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  surface.withValues(alpha: .20),
                  surface.withValues(alpha: .91),
                  surface,
                ],
                stops: const [0, .48, 1],
              ),
            ),
          ),
        ),
        content,
      ],
    );
  }
}
