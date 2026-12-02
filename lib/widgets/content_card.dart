import 'package:flutter/material.dart';

import '../models/content_item.dart';
import '../theme/app_theme.dart';
import '../utils/network_headers.dart';
import 'level_selector.dart';
import 'section_card.dart';

/// 频道列表里的内容卡片：封面（无封面时用频道色占位）+ 标题 + 时长/集数 + 年级。
class ContentCard extends StatelessWidget {
  const ContentCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onLongPress,
  });

  final ContentItem item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(item.category);

    return SectionCard(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: 22,
      child: Row(
        // ListView 给子项的高度是无界的，这里不能用 stretch，否则整列卡片无法布局。
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Cover(item: item, style: style),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      LevelBadge(
                        label: item.isCustom ? '我添加' : item.levelBadgeLabel,
                        color: item.isCustom
                            ? style.color
                            : LevelStyle.colorOf(item.primaryLevel.key),
                        dense: true,
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.schedule_rounded,
                        size: 13,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          item.durationLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (item.tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.tags.take(2).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: style.color.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.item, required this.style});

  final ContentItem item;
  final CategoryStyle style;

  @override
  Widget build(BuildContext context) {
    final Widget placeholder = _CoverPlaceholder(style: style);

    return Hero(
      tag: 'cover_${item.id}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 116,
          height: 92,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (item.cover != null)
                Image.network(
                  item.cover!,
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  headers: bilibiliImageHeaders,
                  errorBuilder:
                      (BuildContext context, Object error, StackTrace? stack) =>
                          placeholder,
                  loadingBuilder:
                      (
                        BuildContext context,
                        Widget child,
                        ImageChunkEvent? progress,
                      ) {
                        if (progress == null) return child;
                        return placeholder;
                      },
                )
              else
                placeholder,
              // 底部压暗，保证角标文字可读。
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 30,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x66000000)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 7,
                top: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    style.emoji,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
              Positioned(
                right: 7,
                bottom: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.play_circle_fill_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      item.episodes > 1
                          ? '${item.episodes} 集'
                          : item.durationLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.style});

  final CategoryStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [style.softColor, Colors.white],
        ),
      ),
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: style.color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(style.icon, size: 21, color: style.color),
        ),
      ),
    );
  }
}
