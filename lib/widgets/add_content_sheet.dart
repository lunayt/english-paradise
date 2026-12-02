import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/content_item.dart';
import '../services/bilibili_metadata.dart';
import '../services/bilibili_resolver.dart';
import '../theme/app_theme.dart';

/// 打开「新增内容」面板。成功后返回新内容，取消/失败返回 null。
Future<ContentItem?> showAddContentSheet(
  BuildContext context, {
  required String category,
  required String categoryName,
}) {
  return showModalBottomSheet<ContentItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) => AddContentSheet(
      category: category,
      categoryName: categoryName,
    ),
  );
}

/// 粘贴 B 站链接 → 自动拉取标题/封面/时长/分P → 写入本地数据库。
class AddContentSheet extends StatefulWidget {
  const AddContentSheet({
    super.key,
    required this.category,
    required this.categoryName,
  });

  final String category;
  final String categoryName;

  @override
  State<AddContentSheet> createState() => _AddContentSheetState();
}

class _AddContentSheetState extends State<AddContentSheet> {
  final TextEditingController _controller = TextEditingController();
  final BilibiliMetadataService _metadata = BilibiliMetadataService();

  /// 网页版的降级方案：浏览器受跨域限制拿不到 B 站接口，
  /// 只要能识别出 BV 号，就让家长手填标题和集数，内容照样能加进来。
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _episodeController = TextEditingController(
    text: '1',
  );
  bool _manual = false;
  String? _manualBvid;
  String? _manualUrl;

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _titleController.dispose();
    _episodeController.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      setState(() => _error = '剪贴板里没有链接');
      return;
    }
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    setState(() => _error = null);
  }

  Future<void> _submit() async {
    if (_loading) return;
    final String link = _controller.text.trim();
    if (link.isEmpty) {
      setState(() => _error = '请先粘贴 B 站视频链接');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final BilibiliVideoMeta meta = await _metadata.fetch(link);
      if (!mounted) return;

      final ContentItem item = ContentItem(
        id: 'custom_${widget.category}_${meta.bvid.toLowerCase()}',
        title: meta.title,
        category: widget.category,
        grades: const <int>[],
        stages: const <String>[],
        url: meta.canonicalUrl,
        cover: meta.cover,
        duration: meta.duration,
        episodes: meta.episodes,
        tags: const <String>[],
        task: widget.category == 'parentchild'
            ? '和孩子一起看这集，跟读 3 句并录音'
            : null,
      );

      final ContentRepository repo = context.read<ContentRepository>();
      final bool added = await repo.addCustomItem(item);
      if (!mounted) return;
      if (!added) {
        setState(() {
          _loading = false;
          _error = '这个视频已经在${widget.categoryName}里了';
        });
        return;
      }
      Navigator.of(context).pop(item);
    } on ResolveException catch (error) {
      if (mounted) _handleFetchFailure(error.message);
    } on BilibiliMetaException catch (error) {
      if (mounted) _handleFetchFailure(error.message);
    } catch (_) {
      if (mounted) _handleFetchFailure('拉取或保存失败，请重试');
    }
  }

  /// 自动拉取失败时的兜底。
  ///
  /// 网页版无法跨域读取 B 站接口（浏览器安全限制，绕不过去），
  /// 所以只要链接里有 BV 号，就切到「手动填写」，让家长补标题和集数。
  void _handleFetchFailure(String message) {
    final String? bvid = BilibiliResolver.extractBvid(_controller.text);
    if (kIsWeb && bvid != null) {
      setState(() {
        _loading = false;
        _manual = true;
        _manualBvid = bvid;
        _manualUrl = 'https://www.bilibili.com/video/$bvid';
        _error = null;
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = 'B 站视频 $bvid';
        }
      });
      return;
    }
    setState(() {
      _loading = false;
      _error = kIsWeb && bvid == null
          ? '网页版无法解析 b23.tv 短链：请在 B 站 App 里复制「完整链接」再粘贴'
          : message;
    });
  }

  /// 手动填写后保存（不拉封面与时长，卡片使用频道色占位图）。
  Future<void> _submitManual() async {
    final String bvid = _manualBvid ?? '';
    if (bvid.isEmpty) return;
    final String title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = '请先给这个内容起个名字');
      return;
    }
    final int episodes = int.tryParse(_episodeController.text.trim()) ?? 1;
    final ContentItem item = ContentItem(
      id: 'custom_${widget.category}_${bvid.toLowerCase()}',
      title: title,
      category: widget.category,
      grades: const <int>[],
      stages: const <String>[],
      url: _manualUrl ?? 'https://www.bilibili.com/video/$bvid',
      episodes: episodes < 1 ? 1 : episodes,
      task: widget.category == 'parentchild'
          ? '和孩子一起看这集，跟读 3 句并录音'
          : null,
    );

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ContentRepository repo = context.read<ContentRepository>();
      final bool added = await repo.addCustomItem(item);
      if (!mounted) return;
      if (!added) {
        setState(() {
          _loading = false;
          _error = '这个视频已经在${widget.categoryName}里了';
        });
        return;
      }
      Navigator.of(context).pop(item);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '保存失败，请重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(widget.category);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: style.gradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(style.icon, color: Colors.white, size: 23),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '新增${widget.categoryName}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _manual
                                ? '网页版拿不到视频标题，填一下就能加进来'
                                : '粘贴 B 站链接，自动拉取标题和封面',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_manual) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: style.softColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 17,
                          color: style.color,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '已识别视频编号 ${_manualBvid ?? ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: style.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleController,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: '内容标题（例如：Peppa Pig 第一季）',
                      prefixIcon: const Icon(
                        Icons.title_rounded,
                        size: 20,
                        color: AppColors.muted,
                      ),
                      fillColor: AppColors.bg,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: style.color, width: 1.6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _episodeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitManual(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: '集数（单集视频填 1）',
                      prefixIcon: const Icon(
                        Icons.format_list_numbered_rounded,
                        size: 20,
                        color: AppColors.muted,
                      ),
                      fillColor: AppColors.bg,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: style.color, width: 1.6),
                      ),
                    ),
                  ),
                ] else ...[
                TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: '例如 https://b23.tv/1IAvLcf',
                    prefixIcon: const Icon(
                      Icons.link_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                    suffixIcon: IconButton(
                      tooltip: '粘贴',
                      onPressed: _loading ? null : _paste,
                      icon: const Icon(
                        Icons.content_paste_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ),
                    fillColor: AppColors.bg,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: _error == null
                            ? AppColors.line
                            : const Color(0xFFE5484D),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: _error == null
                            ? style.color
                            : const Color(0xFFE5484D),
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFE5484D),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _loading
                        ? null
                        : (_manual ? _submitManual : _submit),
                    style: FilledButton.styleFrom(
                      backgroundColor: style.color,
                      minimumSize: const Size(0, 52),
                    ),
                    child: _loading
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 9),
                              Text('正在拉取…'),
                            ],
                          )
                        : Text(_manual ? '保存到${widget.categoryName}' : '拉取并添加'),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    _manual
                        ? '编号会写进内容里，点开就能播放\n添加后保存在本机，重启不丢失'
                        : kIsWeb
                        ? '支持 bilibili.com 视频链接（可含 BV 号）\n网页版拿不到 B 站接口时会让您手动填标题'
                        : '支持 b23.tv 短链 / bilibili.com 视频链接\n添加后保存在本机，重启不丢失',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.5,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
