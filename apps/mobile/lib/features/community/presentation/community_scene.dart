import 'package:starry/core/design/ink_menu.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/community/data/community_gateway.dart';
import 'package:starry/features/community/presentation/community_widgets.dart';
import 'package:starry/shared/widgets/tab_headers.dart';
import 'package:flutter/material.dart';

class CommunityScene extends StatefulWidget {
  const CommunityScene({
    required this.gateway,
    required this.items,
    required this.hotItems,
    required this.loading,
    required this.failed,
    required this.tab,
    required this.onTab,
    required this.onRefresh,
    required this.onPublish,
    required this.onDetail,
    required this.onInstall,
    required this.onFavorite,
    required this.onLike,
    required this.search,
    required this.onSearch,
    required this.installing,
    required this.onMore,
    required this.hasMore,
    this.onPartners,
    super.key,
  });

  final CommunityGateway gateway;
  final List<CommunityShare> items, hotItems;
  final bool loading, failed, hasMore;
  final int tab;
  final ValueChanged<int> onTab;
  final Future<void> Function() onRefresh;
  final VoidCallback onPublish, onMore;
  final VoidCallback? onPartners;
  final ValueChanged<CommunityShare> onDetail, onInstall, onFavorite, onLike;
  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final Set<String> installing;

  @override
  State<CommunityScene> createState() => _CommunitySceneState();
}

class _CommunitySceneState extends State<CommunityScene> {
  int _category = 0;
  static const _categories = ['推荐', '朋友', '学习', '生活'];

  void _scope(int tab) {
    setState(() {
      _category = 0;
    });
    widget.search.clear();
    widget.onTab(tab);
  }

  Future<void> _creator() async {
    final value = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheet) => InkMenuSurface(
        child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final entry in const [
                  (3, 'share', '我的分享'),
                  (2, 'star', '我的收藏'),
                  (4, 'people', '分享搭子'),
                ])
                  InkMenuRow(
                      title: entry.$3,
                      art: entry.$2,
                      last: entry.$1 == 4,
                      onTap: () => Navigator.pop(sheet, entry.$1)),
              ]),
            )),
      ),
    );
    if (!mounted || value == null) return;
    if (value == 4) {
      widget.onPublish();
    } else {
      _scope(value);
    }
  }

  Widget _searchBar() {
    final c = TodayColors.of(context);
    return TodayGlassCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
      child: SizedBox(
        height: 41,
        child: Row(
          children: [
            sketchIcon('search', 24),
            const SizedBox(width: 9),
            Expanded(
              child: TextField(
                controller: widget.search,
                onChanged: (value) {
                  setState(() => _category = 0);
                  widget.onSearch(value);
                },
                style: TextStyle(
                  fontSize: 15,
                  height: 1.3,
                  color: c.mainInk,
                ),
                decoration: InputDecoration(
                  hintText: '搜索搭子',
                  filled: false,
                  hintStyle: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w400,
                    color: c.subInk,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryTab(int index) {
    final selected = _category == index;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() => _category = index);
          widget.onSearch(
            index == 0 ? '' : const ['', '朋友', '学习', '生活'][index],
          );
        },
        child: InkFilterLabel(_categories[index], selected: selected),
      ),
    );
  }

  static String _preview(String introduction) {
    final text = introduction.trim();
    final end = text.indexOf(RegExp(r'[。！？!?\n]'));
    final sentence = end < 0 ? text : text.substring(0, end + 1).trimRight();
    if (sentence.characters.length <= 16) return sentence;
    final prefix = sentence.characters.take(16).join();
    final pause = prefix.lastIndexOf(RegExp('[，,；;、]'));
    return pause >= 5 ? prefix.substring(0, pause) : '$prefix…';
  }

  Widget _row(CommunityShare share, {required bool showDivider}) {
    final c = TodayColors.of(context);
    final installed = share.installedRoleId != null;
    final busy = widget.installing.contains(share.id);
    final portrait =
        share.useRemoteAvatar ? null : InkPortrait.fromAsset(share.avatarAsset);
    final width = MediaQuery.sizeOf(context).width;
    final narrow =
        width < 350 || MediaQuery.textScalerOf(context).scale(14) > 17;
    final primaryTag =
        (share.shareTags.isEmpty ? share.traits : share.shareTags)
            .where((tag) => tag.trim().isNotEmpty)
            .firstOrNull;
    return Material(
      key: ValueKey('community-share-${share.id}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onDetail(share),
        child: Container(
          constraints: const BoxConstraints(minHeight: 80),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: showDivider
              ? BoxDecoration(
                  border: StitchBorder(
                      c.isDark ? c.divider : const Color(0x443c6092)),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (portrait != null)
                ClipOval(
                    child: Image.asset(portrait,
                        width: narrow ? 50 : 58,
                        height: narrow ? 50 : 58,
                        excludeFromSemantics: true))
              else
                SharedCompanionAvatar(
                  share: share,
                  gateway: widget.gateway,
                  size: narrow ? 50 : 58,
                  cornerRadius: 29,
                ),
              SizedBox(width: narrow ? 9 : 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Wrap(
                                spacing: 7,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                              Text(
                                share.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.25,
                                  fontWeight: FontWeight.w600,
                                  color: c.mainInk,
                                ),
                              ),
                              if (primaryTag != null) ...[
                                Container(
                                  constraints:
                                      BoxConstraints(maxWidth: width * .22),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: c.isDark
                                        ? c.tagBg
                                        : const Color(0xffffe8cc),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    primaryTag,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.2,
                                      fontWeight: FontWeight.w400,
                                      color: c.isDark
                                          ? c.tagFg
                                          : const Color(0xff81481d),
                                    ),
                                  ),
                                ),
                              ],
                            ])),
                        const SizedBox(width: 6),
                        SketchLabel(
                            busy
                                ? '添加中'
                                : installed
                                    ? '已添加'
                                    : '加搭子',
                            art: busy || installed || narrow ? null : 'add',
                            compact: true,
                            muted: busy || installed,
                            tint: const Color(0xffd2e8ff),
                            onTap: busy || installed
                                ? null
                                : () => widget.onInstall(share)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _preview(share.introduction),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w400,
                        color: c.subInk,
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

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final personal = widget.tab == 2 || widget.tab == 3;
    return PaperBackdrop.tab(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primaryBg,
          backgroundColor: c.solidSurface,
          onRefresh: widget.onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 138),
            children: [
              SearchHeader(
                search: _searchBar(),
                tooltip: '分享搭子',
                actionLabel: '发布',
                onCreate: widget.onPublish,
                onLongPress: _creator,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 9, bottom: 7),
                child: Row(
                  children: [
                    for (var i = 0; i < _categories.length; i++)
                      Expanded(child: _categoryTab(i)),
                  ],
                ),
              ),
              if (personal)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.tab == 2 ? '我的收藏' : '我的分享',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: c.mainInk,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _scope(5),
                        child: const Text('返回广场'),
                      ),
                    ],
                  ),
                ),
              if (widget.loading && widget.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(36),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: c.primaryBg,
                      strokeWidth: 2.6,
                    ),
                  ),
                )
              else if (widget.failed && widget.items.isEmpty)
                CommunityEmpty(
                  title: '社区暂时没有连接上',
                  description: '稍后重试，或者下拉刷新。',
                  action: '重新加载',
                  onAction: widget.onRefresh,
                )
              else if (widget.items.isEmpty)
                CommunityEmpty(
                  title: personal ? '这里还没有搭子分享' : '还没有相关搭子分享',
                  description: widget.search.text.isEmpty
                      ? '分享你的搭子，也发现合拍的朋友。'
                      : '试试其他关键词。',
                  onAction: widget.tab == 2 ? null : widget.onPublish,
                )
              else ...[
                TodayGlassCard(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.items.length; i++)
                        _row(
                          widget.items[i],
                          showDivider: i < widget.items.length - 1,
                        ),
                    ],
                  ),
                ),
                if (widget.hasMore)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Center(
                      child: TextButton(
                        onPressed: widget.onMore,
                        child: const Text('加载更多'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
