import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/content_item.dart';
import '../models/study_level.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/add_content_sheet.dart';
import '../widgets/app_background.dart';
import '../widgets/content_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/level_selector.dart';
import '../widgets/manage_content_sheet.dart';

/// 频道页：频道内搜索 + 年级筛选 + 内容卡片列表。
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key, required this.category});

  final CategoryInfo category;

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  StudyLevel? _level;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ContentRepository repo = context.watch<ContentRepository>();
    final CategoryStyle style = CategoryStyle.of(widget.category.key);
    final List<ContentItem> results = repo.filter(
      category: widget.category.key,
      level: _level,
      query: _query,
    );
    final int totalInCategory = repo.byCategory(widget.category.key).length;

    return Scaffold(
      body: AppBackground(
        showBlobs: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: _buildHeader(context, style),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildSearch(style),
              ),
              const SizedBox(height: 12),
              LevelChips(
                selected: _level,
                onChanged: (StudyLevel? value) =>
                    setState(() => _level = value),
                accent: style.color,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: [
                    Text(
                      _query.isEmpty && _level == null
                          ? '全部内容 · $totalInCategory'
                          : '找到 ${results.length} 个内容',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (_query.isNotEmpty || _level != null)
                      GestureDetector(
                        onTap: _resetFilters,
                        child: Text(
                          '清空筛选',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: style.color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: results.isEmpty
                    ? _buildEmpty(context, style)
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int index) {
                          final ContentItem item = results[index];
                          return ContentCard(
                            item: item,
                            onTap: () => _openPlayer(context, item),
                            onLongPress: item.isCustom
                                ? () => _confirmDelete(item)
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, CategoryStyle style) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: AppShadows.soft,
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 17,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: style.gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: style.color.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Icon(style.icon, color: Colors.white, size: 25),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.category.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(style.emoji, style: const TextStyle(fontSize: 15)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${style.englishName} · ${style.slogan}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: _addContent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              gradient: style.gradient,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: style.color.withValues(alpha: 0.26),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 17, color: Colors.white),
                SizedBox(width: 3),
                Text(
                  '新增',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _openManage,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFD9D9)),
              boxShadow: AppShadows.soft,
            ),
            child: const Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: Color(0xFFE5484D),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearch(CategoryStyle style) {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (String value) => setState(() => _query = value),
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      decoration: InputDecoration(
        hintText: '搜索${widget.category.name}名称',
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 21,
          color: AppColors.muted,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.muted,
                ),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                  FocusScope.of(context).unfocus();
                },
              ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: style.color.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: style.color, width: 1.5),
        ),
      ),
    );
  }

  Future<void> _addContent() async {
    final ContentItem? added = await showAddContentSheet(
      context,
      category: widget.category.key,
      categoryName: widget.category.name,
    );
    if (added == null || !mounted) return;
    setState(() {
      _query = '';
      _searchController.clear();
      _level = null;
    });
    await _openPlayer(context, added);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已添加到${widget.category.name}')));
  }

  Future<void> _openManage() async {
    final ManageContentResult? result = await showManageContentSheet(
      context,
      category: widget.category.key,
      categoryName: widget.category.name,
    );
    if (result == null || result.total == 0 || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(describeManageResult(result))));
  }

  Future<void> _confirmDelete(ContentItem item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '移除这个内容？',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          '“${item.title}”会从本机移除，学习记录不受影响。',
          style: const TextStyle(fontSize: 13, height: 1.5),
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
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<ContentRepository>().removeCustomItem(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已移除')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('移除失败，请重试')));
    }
  }

  Widget _buildEmpty(BuildContext context, CategoryStyle style) {
    final bool searching = _query.trim().isNotEmpty;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 40),
        EmptyState(
          emoji: searching ? '🔍' : '🌱',
          accent: style.color,
          title: searching ? '没有找到「$_query」' : '这个阶段还没有内容，换个阶段试试～',
          hint: searching ? '换个关键词，或清空搜索看看全部内容' : '内容清单会不断补充，也可以请家长替换清单文件',
          action: searching
              ? OutlinedButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  child: const Text('清空搜索'),
                )
              : OutlinedButton(
                  onPressed: _resetFilters,
                  child: const Text('查看全部阶段'),
                ),
        ),
      ],
    );
  }

  void _resetFilters() {
    _searchController.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _query = '';
      _level = null;
    });
  }

  Future<void> _openPlayer(BuildContext context, ContentItem item) async {
    await Navigator.of(context).pushNamed(AppRoutes.player, arguments: item);
  }
}
