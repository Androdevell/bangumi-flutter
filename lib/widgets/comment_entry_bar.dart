import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/visual_style.dart';
import '../core/localization/app_localizations.dart';
import 'ios_navigation_glass.dart';
import 'liquid_glass.dart';

/// 评论列表的输入入口，展开编辑器前保留正文的滚动位置。
class CommentEntryBar extends StatelessWidget {
  const CommentEntryBar({
    super.key,
    required this.onTap,
    this.label,
    this.subdued = false,
    this.icon = Icons.edit_outlined,
  });

  final VoidCallback? onTap;
  final String? label;
  final IconData icon;
  final bool subdued;

  static bool floats(BuildContext context) =>
      IosGlassSurface.isIos(context) || AppVisualStyle.glass(context);

  @override
  Widget build(BuildContext context) {
    final hint = label ?? AppLocalizations.of(context).t('commentHint');
    final floating = floats(context);
    final colors = Theme.of(context).colorScheme;
    const radius = 28.0;
    final shape = BorderRadius.circular(radius);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 21),
          const SizedBox(width: 10),
          Expanded(child: Text(hint)),
        ],
      ),
    );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child:
                floating
                    ? IosGlassSurface(
                      radius: radius,
                      tintOpacity: .22,
                      subdued: subdued,
                      child: IosGlassTapTarget(
                        borderRadius: shape,
                        color:
                            subdued
                                ? colors.surface.withValues(alpha: .74)
                                : Colors.transparent,
                        onTap:
                            onTap == null
                                ? null
                                : () {
                                  HapticFeedback.lightImpact();
                                  onTap!();
                                },
                        child: content,
                      ),
                    )
                    : AdaptiveActionSurface(
                      child: InkWell(
                        borderRadius: shape,
                        onTap: onTap,
                        child: content,
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}
