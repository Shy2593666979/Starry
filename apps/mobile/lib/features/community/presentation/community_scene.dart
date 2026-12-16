import 'package:bingo/core/design/companion_launch_ui.dart';
import 'package:bingo/core/theme/home_palette.dart';
import 'package:bingo/features/community/data/community_gateway.dart';
import 'package:bingo/features/community/presentation/community_widgets.dart';
import 'package:flutter/material.dart';

class CommunityScene extends StatefulWidget {
  const CommunityScene(
      {required this.gateway,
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
      super.key});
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
        showDragHandle: true,
        backgroundColor: HomePalette.recentSurface,
        builder: (sheet) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final entry in [
                (3, Icons.edit_note_rounded, '我的分享'),
                (2, Icons.favorite_border_rounded, '我的收藏'),
                (4, Icons.add_rounded, '分享搭子')
              ])
                ListTile(
                    leading: Icon(entry.$2, color: HomePalette.accent),
                    title: Text(entry.$3,
                        style: const TextStyle(
                            color: HomePalette.ink,
                            fontWeight: FontWeight.w600)),
                    onTap: () => Navigator.pop(sheet, entry.$1)),
            ])));
    if (!mounted || value == null) return;
    if (value == 4) {
      widget.onPublish();
    } else {
      _scope(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final personal = widget.tab == 2 || widget.tab == 3;
    final narrow = CompanionLaunch.narrow(context);
    return MainApricotBackdrop(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: HomePalette.accent,
          backgroundColor: HomePalette.recentSurface,
          onRefresh: widget.onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              // 1. Clean Top Search Bar + Dark Circle '+' Publish Button (社区 B1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: HomePalette.recentSurface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: HomePalette.entryBorder.withValues(alpha: .7),
                          ),
                          boxShadow: HomePalette.controlShadow,
                        ),
                        child: TextField(
                          controller: widget.search,
                          onChanged: (value) {
                            setState(() => _category = 0);
                            widget.onSearch(value);
                          },
                          style: CompanionLaunch.text(14, color: HomePalette.ink),
                          decoration: InputDecoration(
                            hintText: '搜索搭子',
                            filled: false,
                            hintStyle: CompanionLaunch.text(14,
                                color: const Color(0xFF93847A)),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: Color(0xFF7A6C63),
                            ),
                            prefixIconConstraints: const BoxConstraints(
                                minWidth: 42, minHeight: 44),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: '分享搭子',
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: HomePalette.controlShadow,
                        ),
                        child: Material(
                          color: HomePalette.action,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: widget.onPublish,
                            onLongPress: _creator,
                            child: const SizedBox.square(
                              dimension: 44,
                              child: Icon(
                                Icons.add_rounded,
                                size: 22,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Four Balanced Category Filter Pills
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    for (var i = 0; i < _categories.length; i++) ...[
                      if (i > 0) SizedBox(width: narrow ? 7 : 10),
                      Expanded(child: _categoryChip(i)),
                    ],
                  ],
                ),
              ),

              // 3. Right-aligned Sort Bar (最新 / 最热) or Personal Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 20, 10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 28),
                  child: Row(
                    children: [
                      if (personal) ...[
                        Expanded(
                          child: Text(
                            widget.tab == 2
                                ? '我的收藏'
                                : widget.tab == 3
                                    ? '我的分享'
                                    : '',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: HomePalette.ink,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _scope(5),
                          style: TextButton.styleFrom(
                            foregroundColor: HomePalette.accent,
                            textStyle: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          child: const Text('返回广场'),
                        ),
                      ] else ...[
                        const Spacer(),
                        _sortTab('最新', 0),
                        const SizedBox(width: 20),
                        _sortTab('最热', 5),
                      ],
                    ],
                  ),
                ),
              ),

              if (widget.loading && widget.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: HomePalette.accent,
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
                Container(
                  margin: EdgeInsets.symmetric(horizontal: narrow ? 10 : 16),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: HomePalette.recentSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: HomePalette.entryBorder.withValues(alpha: .7),
                    ),
                    boxShadow: HomePalette.cardShadow,
                  ),
                  child: Column(
                    children: [
                      for (final (index, share) in widget.items.indexed)
                        _post(share, index),
                    ],
                  ),
                ),
                if (widget.hasMore)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Center(
                      child: TextButton(
                        onPressed: widget.onMore,
                        style: TextButton.styleFrom(
                          foregroundColor: HomePalette.accent,
                        ),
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

  Widget _sortTab(String label, int value) {
    final selected = widget.tab == value;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _scope(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: selected ? HomePalette.accent : HomePalette.muted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: selected ? 24 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: HomePalette.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChip(int index) {
    final selected = _category == index;
    return Material(
      color: selected ? HomePalette.accent : HomePalette.pillIdle,
      shape: const StadiumBorder(),
      elevation: 0,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          setState(() => _category = index);
          widget
              .onSearch(index == 0 ? '' : const ['', '朋友', '学习', '生活'][index]);
        },
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Text(
            _categories[index],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              color: selected ? Colors.white : HomePalette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _post(CommunityShare share, int index) {
    final last = index == widget.items.length - 1;
    final tags = (share.shareTags.isNotEmpty ? share.shareTags : share.traits)
        .take(2)
        .toList();
    final installed = share.installedRoleId != null;
    final busy = widget.installing.contains(share.id);
    final author = share.displayAuthor;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final size = narrow ? 54.0 : 62.0;
    return Material(
      key: ValueKey('community-share-${share.id}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onDetail(share),
        child: Column(children: [
          Padding(
            padding: EdgeInsets.symmetric(
                horizontal: narrow ? 10 : 14, vertical: 13),
            child: Row(children: [
              SharedCompanionAvatar(
                  share: share,
                  gateway: widget.gateway,
                  size: size,
                  cornerRadius: 16),
              SizedBox(width: narrow ? 9 : 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Flexible(
                          child: Text(share.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: HomePalette.ink))),
                      if (author != null)
                        Flexible(
                            child: Text('  @$author',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11, color: HomePalette.muted))),
                    ]),
                    const SizedBox(height: 3.5),
                    Text(share.introduction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: Color(0xFF786960))),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, tag) in tags.indexed) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Flexible(
                              child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                                color: const Color(0xFFF3ECE3),
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(tag,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.25,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF6B5B50))),
                          )),
                        ],
                      ]),
                    ],
                  ])),
              const SizedBox(width: 8),
              FilledButton(
                onPressed:
                    busy || installed ? null : () => widget.onInstall(share),
                style: FilledButton.styleFrom(
                    backgroundColor: HomePalette.accent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFEFE7DE),
                    disabledForegroundColor: HomePalette.muted,
                    minimumSize: const Size(62, 32),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 5),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                child: Text(busy
                    ? '添加中'
                    : installed
                        ? '已添加'
                        : '添加'),
              ),
            ]),
          ),
          if (!last)
            const Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: HomePalette.divider),
        ]),
      ),
    );
  }
}
