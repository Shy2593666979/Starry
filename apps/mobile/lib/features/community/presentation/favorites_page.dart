import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'dart:async';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/community/data/community_gateway.dart';
import 'package:starry/features/community/presentation/community_widgets.dart';
import 'package:flutter/material.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage(
      {required this.gateway,
      required this.onOpen,
      this.mine = false,
      super.key});
  final bool mine;
  final CommunityGateway gateway;
  final Future<void> Function(String) onOpen;
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<CommunityShare> _items = [];
  final _removing = <String>{};
  Timer? _searchTimer;
  bool _searching = false;
  String _query = '';
  int _version = 0;
  int? _next, _total;
  bool _loading = true, _moreLoading = false, _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_next == null || _moreLoading || _loading)) return;
    final offset = more ? _next! : 0;
    final version = more ? _version : ++_version;
    setState(() {
      if (more) {
        _moreLoading = true;
      } else {
        _loading = true;
        _moreLoading = false;
      }
      _failed = false;
    });
    try {
      final result = await widget.gateway.listCommunity(
          scope: widget.mine ? 'mine' : 'favorites',
          query: _query,
          sort: 'latest',
          offset: offset);
      if (!mounted || version != _version) return;
      setState(() {
        final rows = more ? [..._items, ...result.items] : result.items;
        _items = {for (final item in rows) item.id: item}.values.toList();
        _next = result.nextOffset;
        _total = result.total;
      });
    } catch (_) {
      if (mounted && version == _version) {
        if (more) {
          showCenterToast(context, '加载未成功，请重试');
        } else {
          setState(() => _failed = true);
        }
      }
    } finally {
      if (mounted && version == _version) {
        setState(() {
          _loading = false;
          _moreLoading = false;
        });
      }
    }
  }

  void _search(String value) {
    _searchTimer?.cancel();
    _query = value.trim();
    _version++;
    _searchTimer = Timer(const Duration(milliseconds: 300), () => _load());
  }

  Future<void> _remove(CommunityShare share) async {
    if (_removing.contains(share.id)) return;
    setState(() => _removing.add(share.id));
    try {
      await widget.gateway.favoriteCompanion(share.id, false);
      if (!mounted) return;
      setState(() => _items.removeWhere((item) => item.id == share.id));
      showCenterToast(context, '已取消收藏');
      await _load();
    } catch (_) {
      if (mounted) showCenterToast(context, '取消收藏未成功，请重试');
    } finally {
      if (mounted) setState(() => _removing.remove(share.id));
    }
  }

  Future<void> _open(CommunityShare share) async {
    await widget.onOpen(share.id);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => ApricotScaffold(
      appBar: AppBar(
          title: Text(widget.mine ? '我的分享' : '我的收藏'),
          centerTitle: true,
          actions: [
            IconButton(
                tooltip: _searching ? '关闭搜索' : '搜索',
                icon: _searching
                    ? const Icon(Icons.close)
                    : sketchIcon('search', 27),
                onPressed: () {
                  setState(() => _searching = !_searching);
                  if (!_searching) _search('');
                })
          ]),
      body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
              children: [
                TodayPageHero(
                  subtitleSize: 18,
                  fontSize: 32,
                  top: 18,
                  title: widget.mine ? '我发布的搭子' : '我收藏的搭子',
                  subtitle: widget.mine
                      ? '管理你在星语发布的搭子信息${_total != null ? '（共 $_total 位）' : ''}。'
                      : '你感兴趣的搭子都在这里${_total != null ? '（共 $_total 位）' : ''}。',
                  bottom: 22,
                ),
                if (_searching) ...[
                  TodayGlassCard(
                    radius: 24,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Row(
                      children: [
                        sketchIcon('search', 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            onChanged: _search,
                            style: TextStyle(
                              fontSize: 16.5,
                              color: TodayColors.of(context).textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: widget.mine ? '搜索我的分享' : '搜索收藏的搭子',
                              hintStyle: TextStyle(
                                fontSize: 16.5,
                                color: TodayColors.of(context).textSecondary,
                              ),
                              filled: false,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 11),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_loading)
                  const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()))
                else if (_failed)
                  Column(children: [
                    Text(widget.mine ? '分享加载失败，请重试' : '收藏加载失败，请重试'),
                    TextButton(onPressed: _load, child: const Text('重新加载'))
                  ])
                else if (_items.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 54),
                      child: Column(children: [
                        inkArt(widget.mine ? 'share' : 'star', 68),
                        const SizedBox(height: 14),
                        Text(
                            widget.mine
                                ? (_query.isEmpty ? '还没有分享的搭子' : '没有找到相关分享')
                                : _query.isEmpty
                                    ? '还没有收藏的搭子'
                                    : '没有找到相关收藏',
                            style: ApricotScaffold.h3Style),
                        const SizedBox(height: 8),
                        Text(
                            _query.isEmpty
                                ? (widget.mine
                                    ? '发布后的搭子会出现在这里。'
                                    : '在分享详情中收藏喜欢的搭子，就能在这里找到。')
                                : '试试其他名字或关键词。',
                            textAlign: TextAlign.center,
                            style: ApricotScaffold.smallStyle),
                      ]))
                else ...[
                  for (final share in _items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TodayGlassCard(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        onTap: () => _open(share),
                        child: Row(
                          children: [
                            ClipOval(
                              child: SharedCompanionAvatar(
                                share: share,
                                gateway: widget.gateway,
                                size: 76,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    share.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          TodayColors.of(context).textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    share.introduction,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: TodayColors.of(context).isDark
                                          ? TodayColors.of(context)
                                              .textSecondary
                                          : const Color(0xFF263E5E),
                                    ),
                                  ),
                                  if (widget.mine) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '${share.likeCount} 人点赞 · ${share.favoriteCount} 人收藏',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: TodayColors.of(context)
                                            .textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!widget.mine)
                              IconButton(
                                tooltip: '取消收藏 ${share.name}',
                                onPressed: _removing.contains(share.id)
                                    ? null
                                    : () => _remove(share),
                                icon: inkArt('star', 32),
                              )
                            else
                              TodayIcon(
                                TodaySymbol.chevronRight,
                                size: 21,
                                color: TodayColors.of(context).textPrimary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_next != null)
                    TextButton(
                        onPressed:
                            _moreLoading ? null : () => _load(more: true),
                        child: Text(_moreLoading ? '加载中…' : '加载更多')),
                ],
              ])));
}
