import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/roles/presentation/recent_conversation_preview.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'dart:math';
import 'dart:async';
import 'package:starry/core/design/reference_design.dart';
import 'package:starry/core/design/starry_icon.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/community/data/community_gateway.dart';
import 'package:starry/features/community/presentation/community_widgets.dart';
import 'package:flutter/material.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:starry/core/design/starry_surface.dart';

class CommunityDetailPage extends StatefulWidget {
  const CommunityDetailPage(
      {required this.gateway,
      required this.shareId,
      required this.onInstalled,
      required this.onOpenCopy,
      this.onChatCopy,
      this.referenceDesign = false,
      super.key});
  final CommunityGateway gateway;
  final String shareId;
  final Future<void> Function(RoleOption) onInstalled;
  final Future<void> Function(String) onOpenCopy;
  final Future<void> Function(String)? onChatCopy;
  final bool referenceDesign;
  @override
  State<CommunityDetailPage> createState() => _CommunityDetailPageState();
}

class _CommunityDetailPageState extends State<CommunityDetailPage> {
  CommunityShare? _share;
  RoleOption? _recentRole;
  String? _installedId, _commentRequest, _commentDraft;
  bool _failed = false,
      _busy = false,
      _reacting = false,
      _sending = false,
      _commentLoading = false,
      _commentFailed = false,
      _moreComments = false;
  final _comment = TextEditingController();
  final _scroll = ScrollController();
  List<CommunityComment> _comments = [];
  CommunityEngagementGateway? get _engagement =>
      widget.gateway is CommunityEngagementGateway
          ? widget.gateway as CommunityEngagementGateway
          : null;
  @override
  void initState() {
    super.initState();
    _load();
    _loadComments();
  }

  @override
  void dispose() {
    _comment.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final loaded = await widget.gateway.getCommunityShare(widget.shareId);
      final share = _installedId == null
          ? loaded
          : loaded.withInstalledRole(_installedId!);
      RoleOption? recentRole = _recentRole;
      if (share.installedRoleId != null &&
          recentRole?.id != share.installedRoleId &&
          widget.gateway is RoleGateway) {
        try {
          final roles = await (widget.gateway as RoleGateway).listRoles();
          recentRole = roles
              .where((role) => role.id == share.installedRoleId)
              .firstOrNull;
        } catch (_) {
          /* The publication remains usable if private history fails. */
        }
      }
      if (mounted) {
        setState(() {
          _share = share;
          _recentRole = recentRole;
          _installedId = share.installedRoleId;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && _share == null) setState(() => _failed = true);
    }
  }

  Future<void> _loadComments({bool append = false}) async {
    if (!mounted || _engagement == null || _commentLoading) return;
    setState(() => _commentLoading = true);
    try {
      final rows = await _engagement!.listCompanionComments(widget.shareId,
          offset: append ? _comments.length : 0);
      if (mounted) {
        setState(() {
          _comments = append ? [..._comments, ...rows] : rows;
          _moreComments = rows.length == 20;
          _commentFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _commentFailed = true);
    } finally {
      if (mounted) setState(() => _commentLoading = false);
    }
  }

  Future<void> _install() async {
    if (_busy) return;
    if (_installedId != null) {
      await (widget.onChatCopy ?? widget.onOpenCopy)(_installedId!);
      return;
    }
    setState(() => _busy = true);
    try {
      final role = await widget.gateway.installCompanion(widget.shareId);
      if (mounted) {
        setState(() {
          _installedId = role.id;
          _recentRole = role;
          _share = _share?.withInstalledRole(role.id);
        });
        showCenterToast(context, '已加入我的搭子，可以开始聊天了');
      }
      unawaited(Future<void>.sync(() => widget.onInstalled(role))
          .catchError((Object error) {
        debugPrint('Could not refresh companions after adding: $error');
      }));
      if (mounted) unawaited(_load());
    } catch (_) {
      if (mounted) showCenterToast(context, '暂时无法加入，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reaction(bool like) async {
    if (_share == null || _reacting) return;
    setState(() => _reacting = true);
    try {
      final next = like
          ? await _engagement!.likeCompanion(widget.shareId, !_share!.liked)
          : await widget.gateway
              .favoriteCompanion(widget.shareId, !_share!.favorite);
      if (mounted) setState(() => _share = next);
    } catch (_) {
      if (mounted) showCenterToast(context, '操作未能保存，请重试');
    } finally {
      if (mounted) setState(() => _reacting = false);
    }
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending || _engagement == null) return;
    if (_commentDraft != text) {
      _commentDraft = text;
      _commentRequest =
          '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
    }
    setState(() => _sending = true);
    try {
      await _engagement!
          .commentCompanion(widget.shareId, text, _commentRequest!);
      if (!mounted) return;
      _comment.clear();
      _commentRequest = null;
      _commentDraft = null;
      await _load();
      await _loadComments();
    } catch (_) {
      if (mounted) showCenterToast(context, '评论发送未确认，重试不会重复发布');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(CommunityComment item) async {
    try {
      await _engagement!.deleteCompanionComment(widget.shareId, item.id);
      await _load();
      await _loadComments();
    } catch (_) {
      if (mounted) showCenterToast(context, '删除失败，请重试');
    }
  }

  Future<void> _more() async {
    final share = _share;
    if (share == null) return;
    final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_installedId != null)
                ListTile(
                    title: const Text('编辑我的搭子'),
                    onTap: () => Navigator.pop(context, 'edit')),
              ListTile(
                  title: Text(share.favorite ? '取消收藏' : '收藏搭子'),
                  onTap: () => Navigator.pop(context, 'favorite')),
              ListTile(
                  title: Text(share.mine ? '撤回分享' : '举报分享'),
                  onTap: () => Navigator.pop(
                      context, share.mine ? 'withdraw' : 'report')),
            ])));
    if (!mounted) return;
    if (action == 'edit' && _installedId != null) {
      await widget.onOpenCopy(_installedId!);
      return;
    }
    if (action == 'favorite') {
      await _reaction(false);
      return;
    }
    if (!mounted) return;
    if (action == 'withdraw') {
      final yes = await showStarryConfirmDialog(context,
          title: '撤回「${share.name}」的分享？',
          message: '其他用户已经加入的搭子副本仍归他们所有。',
          confirmLabel: '撤回',
          destructive: true);
      if (yes == true) {
        try {
          await widget.gateway.withdrawCompanion(share.id);
          if (mounted) Navigator.pop(context);
        } catch (_) {
          if (mounted) showCenterToast(context, '撤回失败，请重试');
        }
      }
    }
    if (!mounted) return;
    if (action == 'report') {
      final reason = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (context) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final text in ['侵权或冒用他人内容', '不适宜内容', '垃圾广告或恶意引导'])
                  ListTile(
                      title: Text(text),
                      onTap: () => Navigator.pop(context, text))
              ])));
      if (reason != null) {
        try {
          await widget.gateway.reportCompanion(share.id, reason);
          if (mounted) showCenterToast(context, '举报已提交');
        } catch (_) {
          if (mounted) showCenterToast(context, '提交失败，请重试');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final share = _share;
    if (share == null || _failed) {
      return ApricotScaffold(
          appBar: AppBar(title: const Text('搭子分享')),
          body: Center(
              child: _failed
                  ? TextButton(onPressed: _load, child: const Text('加载失败，点击重试'))
                  : const CircularProgressIndicator()));
    }
    final published = share.status == 'published';
    final persona = share.persona?['description'] as String?;
    final description = (persona?.trim().isNotEmpty ?? false)
        ? persona!
        : share.persona?['background'] as String? ??
            share.persona?['prompt'] as String? ??
            share.introduction;
    return ApricotScaffold(
        appBar: AppBar(
            title: const Text('搭子分享'),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            actions: [
              IconButton(
                  tooltip: '更多选项',
                  onPressed: _more,
                  icon: const Icon(Icons.more_horiz_rounded))
            ]),
        bottomNavigationBar: ApricotFooter(
            child: Row(children: [
          Expanded(
              flex: 55,
              child: ApricotAltButton(
                  label: share.favorite ? '已收藏' : '收藏',
                  onPressed: published ? () => _reaction(false) : null)),
          const SizedBox(width: 10),
          Expanded(
              flex: 100,
              child: FilledButton(
                  onPressed: _busy || (!published && _installedId == null)
                      ? null
                      : _install,
                  child: Text(_busy
                      ? '正在添加…'
                      : _installedId == null
                          ? '添加为我的搭子'
                          : '进入聊天'))),
        ])),
        body: SafeArea(
            bottom: false,
            child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                children: [
                  ApricotPanel(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              ClipOval(
                                  child: SizedBox.square(
                                      dimension: 84,
                                      child: CompanionPortrait(
                                          share: share,
                                          gateway: widget.gateway,
                                          fit: BoxFit.cover))),
                              const SizedBox(width: 14),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(share.name,
                                        style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w600,
                                            color: TodayColors.of(context)
                                                .mainInk)),
                                    if (share.displayAuthor
                                        case final author?) ...[
                                      const SizedBox(height: 4),
                                      Text('来自社区 · $author分享',
                                          style: TextStyle(
                                              fontSize: 14,
                                              color: TodayColors.of(context)
                                                  .subInk))
                                    ]
                                  ]))
                            ]),
                            Divider(
                                height: 26,
                                color: TodayColors.of(context).divider),
                            if (share.title.isNotEmpty) ...[
                              Text(share.title,
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      color: TodayColors.of(context).mainInk)),
                              const SizedBox(height: 8),
                            ],
                            for (final line in {
                              share.introduction.trim(),
                              description.trim()
                            }.where((v) => v.isNotEmpty))
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(line,
                                      style: TextStyle(
                                          fontSize: 15,
                                          height: 1.5,
                                          color:
                                              TodayColors.of(context).subInk))),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final tag in (share.shareTags.isEmpty
                                      ? share.traits
                                      : share.shareTags)
                                  .take(4))
                                Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                        color: TodayColors.of(context).tagBg,
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    child: Text(tag,
                                        style: TextStyle(
                                            fontSize: 13,
                                            color:
                                                TodayColors.of(context).tagFg)))
                            ]),
                          ])),
                  const SizedBox(height: 12),
                  if (_recentRole != null && widget.gateway is RoleGateway) ...[
                    const ApricotSplitHeader('最近对话'),
                    RecentConversationPreview(
                        role: _recentRole!,
                        gateway: widget.gateway as RoleGateway),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _metric(
                            share.liked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            share.likeCount,
                            published && _engagement != null
                                ? () => _reaction(true)
                                : null,
                            StarryPalette.rose,
                            '点赞'),
                        _commentMetric(share.commentCount),
                        _metric(
                            share.favorite
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            share.favoriteCount,
                            published ? () => _reaction(false) : null,
                            ApricotScaffold.accent,
                            '收藏'),
                      ]),
                  const SizedBox(height: 14),
                  Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: ApricotScaffold.paper,
                          borderRadius: BorderRadius.circular(14)),
                      child: const Text('添加后，TA 会成为你的独立搭子，和你开启新的聊天。',
                          style: ApricotScaffold.smallStyle)),
                  if (share.hasImages)
                    _section(
                        '展示图片',
                        SizedBox(
                            height: 116,
                            child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: share.hasImages
                                    ? (share.imageCount > 0
                                        ? share.imageCount
                                        : 1)
                                    : 1,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, index) => ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: SizedBox(
                                        width: 116,
                                        child: share.hasImages
                                            ? SharedPostImage(
                                                share: share,
                                                gateway: widget.gateway,
                                                index: index,
                                                fallback: CompanionPortrait(
                                                    share: share,
                                                    gateway: widget.gateway))
                                            : CompanionPortrait(
                                                share: share,
                                                gateway: widget.gateway)))))),
                  _section(
                      '评论 · ${share.commentCount}',
                      Column(children: [
                        if (published && _engagement != null)
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                    child: TextField(
                                        controller: _comment,
                                        minLines: 1,
                                        maxLines: 3,
                                        maxLength: 1000,
                                        decoration: const InputDecoration(
                                            hintText: '说点什么吧～',
                                            counterText: '',
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 12)))),
                                const SizedBox(width: 8),
                                TextButton(
                                    onPressed: _sending ? null : _sendComment,
                                    child: Text(_sending ? '发布中' : '发布评论')),
                              ]),
                        if (_commentLoading)
                          const Padding(
                              padding: EdgeInsets.all(12),
                              child: LinearProgressIndicator()),
                        if (_commentFailed)
                          TextButton(
                              onPressed: () => _loadComments(),
                              child: const Text('评论加载失败，点击重试')),
                        if (!_commentLoading && _comments.isEmpty)
                          const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('还没有评论，来聊聊这位搭子吧',
                                  style: TextStyle(
                                      color: refMuted, fontSize: 14))),
                        for (final item in _comments)
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    UserAvatar(
                                        username: item.authorName, size: 30),
                                    const SizedBox(width: 9),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(item.authorName,
                                              style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 4),
                                          Text(item.content,
                                              style: const TextStyle(
                                                  fontSize: 14,
                                                  height: 1.5,
                                                  color: StarryPalette.muted)),
                                        ])),
                                    if (item.mine || share.mine)
                                      IconButton(
                                          tooltip: '删除评论',
                                          onPressed: () => _deleteComment(item),
                                          icon: const Icon(Icons.close_rounded,
                                              size: 16, color: refMuted)),
                                  ])),
                        if (_moreComments)
                          TextButton(
                              onPressed: () => _loadComments(append: true),
                              child: const Text('更多评论')),
                      ])),
                ])));
  }

  Widget _section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 22),
      child: StarrySurface(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        child,
      ])));
  Widget _metric(IconData icon, int value, VoidCallback? onTap, Color color,
          String label) =>
      Semantics(
          label: '$label $value',
          button: true,
          child: InkWell(
              onTap: _reacting ? null : onTap,
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 19, color: color),
                    const SizedBox(width: 5),
                    Text('$value',
                        style: const TextStyle(fontSize: 14, color: refMuted)),
                  ]))));
  Widget _commentMetric(int count) => InkWell(
      onTap: () {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
        }
      },
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const StarryIcon(StarrySymbol.chat, size: 18),
        const SizedBox(width: 5),
        Text('$count', style: const TextStyle(fontSize: 14, color: refMuted))
      ]));
}
