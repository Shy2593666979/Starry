import 'dart:async';

import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/community/data/community_gateway.dart';
import 'package:bingo/features/community/presentation/community_widgets.dart';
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
      appBar:
          AppBar(title: Text(widget.mine ? '我的分享' : '我的收藏'), centerTitle: true),
      body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                SizedBox(
                    height: 43,
                    child: TextField(
                        onChanged: _search,
                        style: const TextStyle(
                            fontSize: 14, color: ApricotScaffold.ink),
                        decoration: InputDecoration(
                            hintText: widget.mine ? '搜索我的分享' : '搜索收藏的搭子',
                            hintStyle: const TextStyle(
                                fontSize: 14,
                                color: ApricotScaffold.searchHint),
                            prefixIcon: const Icon(Icons.search_rounded,
                                size: 20, color: ApricotScaffold.searchHint),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: const BorderSide(
                                    color: ApricotScaffold
                                        .chipSelectedBorder))))),
                const SizedBox(height: 12),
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
                        Icon(Icons.bookmark_border_rounded,
                            size: 36,
                            color:
                                ApricotScaffold.accent.withValues(alpha: .55)),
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
                  ApricotSplitHeader(
                      widget.mine ? '已发布' : '收藏的搭子',
                      action: '${_total ?? _items.length} 位',
                      top: 6,
                      bottom: 12),
                  ApricotPanel(
                      featured: true,
                      padding: const EdgeInsets.symmetric(
                          vertical: 18, horizontal: 14),
                      onTap: () => _open(_items.first),
                      child: Stack(alignment: Alignment.topCenter, children: [
                        Column(children: [
                          ClipOval(
                              child: SharedCompanionAvatar(
                                  share: _items.first,
                                  gateway: widget.gateway,
                                  size: 91)),
                          const SizedBox(height: 10),
                          Text(_items.first.name,
                              style: ApricotScaffold.h1Style),
                          const SizedBox(height: 4),
                          Text(
                              widget.mine
                                  ? '${_items.first.likeCount} 人点赞 · ${_items.first.favoriteCount} 人收藏'
                                  : _items.first.introduction,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: ApricotScaffold.smallStyle),
                        ]),
                        if (!widget.mine)
                          Positioned(
                              top: -6,
                              right: -4,
                              child: IconButton(
                                  tooltip: '取消收藏 ${_items.first.name}',
                                  onPressed:
                                      _removing.contains(_items.first.id)
                                          ? null
                                          : () => _remove(_items.first),
                                  icon: const Icon(Icons.bookmark_rounded,
                                      color: ApricotScaffold.accent,
                                      size: 20))),
                      ])),
                  if (_items.length > 1) ...[
                    const SizedBox(height: 12),
                    ApricotPanel(
                        child: Column(children: [
                      for (var i = 1; i < _items.length; i++)
                        ApricotRow(
                            title: _items[i].name,
                            subtitle: _items[i].introduction,
                            leading: ClipOval(
                                child: SharedCompanionAvatar(
                                    share: _items[i],
                                    gateway: widget.gateway,
                                    size: 50)),
                            showChevron: widget.mine,
                            trailing: widget.mine
                                ? null
                                : IconButton(
                                    tooltip: '取消收藏 ${_items[i].name}',
                                    onPressed:
                                        _removing.contains(_items[i].id)
                                            ? null
                                            : () => _remove(_items[i]),
                                    icon: const Icon(Icons.bookmark_rounded,
                                        color: ApricotScaffold.accent,
                                        size: 20)),
                            showDivider: i < _items.length - 1,
                            onTap: () => _open(_items[i])),
                    ])),
                  ],
                  if (_next != null)
                    TextButton(
                        onPressed:
                            _moreLoading ? null : () => _load(more: true),
                        child: Text(_moreLoading ? '加载中…' : '加载更多')),
                ],
              ])));
}
