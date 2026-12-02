import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/content_item.dart';
import '../theme/app_theme.dart';
import '../utils/network_headers.dart';

/// 管理面板关闭时返回的操作统计，页面用它拼提示文案。
class ManageContentResult {
  const ManageContentResult({
    this.deleted = 0,
    this.hidden = 0,
    this.restored = 0,
  });

  final int deleted;
  final int hidden;
  final int restored;

  int get total => deleted + hidden + restored;
}

/// 把操作统计转成给家长的提示文案，如「已删除 2 个 · 隐藏 1 个」。
String describeManageResult(ManageContentResult result) {
  final List<String> parts = <String>[];
  if (result.deleted > 0) parts.add('删除 ${result.deleted} 个');
  if (result.hidden > 0) parts.add('隐藏 ${result.hidden} 个');
  if (result.restored > 0) parts.add('恢复 ${result.restored} 个');
  return parts.isEmpty ? '' : '已${parts.join(' · ')}';
}

/// 打开「管理本模块内容」面板。关闭时返回本次的隐藏 / 恢复 / 删除统计。
Future<ManageContentResult?> showManageContentSheet(
  BuildContext context, {
  required String category,
  required String categoryName,
}) {
  return showModalBottomSheet<ManageContentResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) =>
        ManageContentSheet(category: category, categoryName: categoryName),
  );
}

/// 管理面板分三段：
/// 1. 「新增」添加的视频：勾选后批量删除（不可恢复）；
/// 2. 内置内容：可隐藏（只在本机屏蔽，清单文件不动）；
/// 3. 已隐藏：列出被隐藏的内置内容，可单条或一键恢复。
class ManageContentSheet extends StatefulWidget {
  const ManageContentSheet({
    super.key,
    required this.category,
    required this.categoryName,
  });

  final String category;
  final String categoryName;

  @override
  State<ManageContentSheet> createState() => _ManageContentSheetState();
}

class _ManageContentSheetState extends State<ManageContentSheet> {
  final Set<String> _selected = <String>{};
  bool _busy = false;
  String? _error;
  int _deletedCount = 0;
  int _hiddenCount = 0;
  int _restoredCount = 0;

  ManageContentResult get _result => ManageContentResult(
    deleted: _deletedCount,
    hidden: _hiddenCount,
    restored: _restoredCount,
  );

  void _close() {
    Navigator.of(context).pop(_result);
  }

  void _toggle(String id) {
    setState(() {
      _error = null;
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  Future<void> _hide(ContentItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<ContentRepository>().hideBuiltInItem(item.id);
      if (!mounted) return;
      setState(() {
        _hiddenCount++;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '隐藏失败，请重试';
      });
    }
  }

  Future<void> _restore(ContentItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<ContentRepository>().restoreBuiltInItem(item.id);
      if (!mounted) return;
      setState(() {
        _restoredCount++;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '恢复失败，请重试';
      });
    }
  }

  Future<void> _restoreAll() async {
    if (_busy) return;
    final ContentRepository repo = context.read<ContentRepository>();
    final int count = repo.hiddenCount;
    if (count == 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.restoreAllBuiltInItems();
      if (!mounted) return;
      setState(() {
        _restoredCount += count;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '恢复失败，请重试';
      });
    }
  }

  Future<void> _deleteSelected(List<ContentItem> items) async {
    final Set<String> ids = _selected
        .where((String id) => items.any((ContentItem item) => item.id == id))
        .toSet();
    if (ids.isEmpty || _busy) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '删除选中的视频？',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          '将从本机移除 ${ids.length} 个已添加的视频，删除后不可恢复。\n内置内容不受影响。',
          style: const TextStyle(fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFE5484D),
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final ContentRepository repo = context.read<ContentRepository>();
    int deleted = 0;
    try {
      for (final String id in ids) {
        await repo.removeCustomItem(id);
        deleted++;
      }
      if (!mounted) return;
      setState(() {
        _deletedCount += deleted;
        _selected.removeAll(ids);
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _deletedCount += deleted;
        _error = deleted > 0 ? '已删除 $deleted 个，剩余删除失败，请重试' : '删除失败，请重试';
        _selected.removeAll(ids);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ContentRepository repo = context.watch<ContentRepository>();
    final List<ContentItem> customItems = repo
        .byCategory(widget.category)
        .where((ContentItem item) => item.isCustom)
        .toList();
    final List<ContentItem> builtIn = repo.builtInByCategory(widget.category);
    final List<ContentItem> builtInVisible = builtIn
        .where((ContentItem item) => !repo.isHidden(item.id))
        .toList();
    final List<ContentItem> builtInHidden = builtIn
        .where((ContentItem item) => repo.isHidden(item.id))
        .toList();
    final double height = MediaQuery.sizeOf(context).height * 0.8;

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE8E8),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: Color(0xFFE5484D),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '管理${widget.categoryName}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '「新增」添加的可勾选删除；内置内容可隐藏 / 恢复',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _close,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFE5484D),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 9),
                children: [
                  _sectionHeader(
                    '我添加的视频',
                    customItems.length,
                    trailing: customItems.isEmpty
                        ? null
                        : TextButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    setState(() {
                                      if (_selected.length ==
                                          customItems.length) {
                                        _selected.clear();
                                      } else {
                                        _selected
                                          ..clear()
                                          ..addAll(
                                            customItems.map(
                                              (ContentItem item) => item.id,
                                            ),
                                          );
                                      }
                                    });
                                  },
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFE5484D),
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            child: Text(
                              _selected.length == customItems.length
                                  ? '取消全选'
                                  : '全选',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
                  if (customItems.isEmpty)
                    _hintBox(
                      '还没有添加过视频。回到${widget.categoryName}，点右上角「新增」粘贴 B 站链接。',
                    )
                  else
                    for (final ContentItem item in customItems) ...[
                      _ManageTile(
                        item: item,
                        checked: _selected.contains(item.id),
                        onTap: _busy ? null : () => _toggle(item.id),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 14),
                  _sectionHeader(
                    '内置内容',
                    builtInVisible.length,
                    caption: '隐藏后列表里不再显示，可随时恢复',
                  ),
                  if (builtInVisible.isEmpty)
                    _hintBox('内置内容都已被隐藏，可在下方「已隐藏」里恢复。')
                  else
                    for (final ContentItem item in builtInVisible) ...[
                      _BuiltInTile(
                        item: item,
                        hidden: false,
                        busy: _busy,
                        onAction: () => _hide(item),
                      ),
                      const SizedBox(height: 8),
                    ],
                  if (builtInHidden.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _sectionHeader(
                      '已隐藏',
                      builtInHidden.length,
                      trailing: TextButton(
                        onPressed: _busy ? null : _restoreAll,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.green,
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const Text(
                          '全部恢复',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    for (final ContentItem item in builtInHidden) ...[
                      _BuiltInTile(
                        item: item,
                        hidden: true,
                        busy: _busy,
                        onAction: () => _restore(item),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
            if (_selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _deleteSelected(customItems),
                    icon: _busy
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_rounded, size: 19),
                    label: Text(
                      _busy ? '正在删除…' : '删除选中（${_selected.length}）',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE5484D),
                      disabledBackgroundColor: const Color(
                        0xFFE5484D,
                      ).withValues(alpha: 0.35),
                      minimumSize: const Size(0, 52),
                    ),
                  ),
                ),
              ),
            if (_result.total > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text(
                  '${describeManageResult(_result)}，回到列表即可看到',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _busy ? null : _close,
                  child: const Text('完成'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(
    String title,
    int count, {
    String? caption,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
      child: Row(
        children: [
          Text(
            '$title · $count',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              caption ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _hintBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          height: 1.55,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

/// 内容封面小图，加载失败时用底色 + 图标兜底。
class _Thumb extends StatelessWidget {
  const _Thumb({required this.cover});

  final String? cover;

  @override
  Widget build(BuildContext context) {
    final Widget placeholder = Container(
      color: AppColors.bg,
      alignment: Alignment.center,
      child: const Icon(Icons.movie_rounded, size: 20, color: AppColors.muted),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 66,
        height: 50,
        child: cover != null
            ? Image.network(
                cover!,
                fit: BoxFit.cover,
                cacheWidth: 220,
                headers: bilibiliImageHeaders,
                errorBuilder: (_, __, ___) => placeholder,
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
            : placeholder,
      ),
    );
  }
}

/// 家长添加的视频行：勾选后批量删除。
class _ManageTile extends StatelessWidget {
  const _ManageTile({
    required this.item,
    required this.checked,
    required this.onTap,
  });

  final ContentItem item;
  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: checked ? const Color(0xFFFFF1F1) : AppColors.bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: checked ? const Color(0xFFE5484D) : AppColors.line,
            ),
          ),
          child: Row(
            children: [
              IgnorePointer(
                child: Checkbox(
                  value: checked,
                  onChanged: (_) {},
                  activeColor: const Color(0xFFE5484D),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 4),
              _Thumb(cover: item.cover),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.episodes > 1
                          ? '共 ${item.episodes} 集'
                          : item.durationLabel,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.muted,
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

/// 内置内容行：右侧「隐藏」或「恢复」按钮，点一下立即生效。
class _BuiltInTile extends StatelessWidget {
  const _BuiltInTile({
    required this.item,
    required this.hidden,
    required this.busy,
    required this.onAction,
  });

  final ContentItem item;
  final bool hidden;
  final bool busy;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          _Thumb(cover: item.cover),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: hidden ? AppColors.muted : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.levelBadgeLabel} · '
                  '${item.episodes > 1 ? '共 ${item.episodes} 集' : item.durationLabel}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: busy ? null : onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: hidden ? AppColors.greenSoft : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: hidden ? AppColors.greenSoft : AppColors.line,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    hidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 14,
                    color: hidden ? AppColors.green : AppColors.muted,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    hidden ? '恢复' : '隐藏',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: hidden ? AppColors.green : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
