import 'dart:async';

import 'package:bingo/core/role_avatar_store.dart';
import 'package:bingo/core/theme/app_theme.dart';
import 'package:bingo/core/theme/home_palette.dart';
import 'package:bingo/core/widgets/recent_chat_feedback.dart';
import 'package:bingo/core/widgets/unread_badge.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/group_chat/data/group_gateway.dart';
import 'package:bingo/features/roles/data/local_role_order_store.dart';
import 'package:bingo/features/roles/presentation/home_companion_carousel.dart';
import 'package:bingo/features/roles/presentation/home_editorial_art.dart';
import 'package:bingo/features/roles/presentation/home_greeting.dart';
import 'package:bingo/features/stickers/sticker.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:bingo/shared/widgets/avatar_frame.dart';
import 'package:bingo/shared/widgets/group_avatar.dart';
import 'package:flutter/material.dart';

class CompanionSpacePage extends StatefulWidget {
  const CompanionSpacePage(
      {required this.gateway,
      required this.groups,
      required this.userId,
      required this.onChat,
      required this.onDetail,
      required this.onOpenGroup,
      required this.onCreateGroup,
      required this.onCreateRole,
      required this.onAllGroups,
      required this.onCommunity,
      required this.onMessages,
      this.onEntertainment,
      this.onReady,
      this.showHeader = true,
      this.nickname,
      this.active = true,
      super.key});
  final RoleGateway gateway;
  final GroupGateway groups;
  final String userId;
  final Future<void> Function(RoleOption) onChat, onDetail;
  final Future<void> Function(ChatGroup) onOpenGroup;
  final Future<void> Function(String) onCreateGroup;
  final Future<void> Function() onCreateRole;
  final VoidCallback? onReady, onEntertainment;
  final VoidCallback onAllGroups, onCommunity, onMessages;
  final bool showHeader, active;
  final String? nickname;
  @override
  State<CompanionSpacePage> createState() => CompanionSpacePageState();
}

class CompanionSpacePageState extends State<CompanionSpacePage> {
  bool _startupReported = false;
  List<RoleOption>? _roles;
  List<ChatGroup> _groups = [];
  bool _failed = false, _loading = false;
  int _version = 0;
  final _order = const AndroidLocalRoleOrderStore();
  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  @override
  void didUpdateWidget(covariant CompanionSpacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _version++;
      _loading = false;
      _roles = null;
      _groups = [];
      unawaited(refresh());
    }
  }

  Future<void> createCompanion() => widget.onCreateRole();
  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    final version = ++_version;
    try {
      final result = await Future.wait<Object>(
          [widget.gateway.listRoles(), widget.groups.listGroups()]);
      List<String> order = [];
      try {
        order = await _order.load(widget.userId);
      } catch (_) {}
      if (!mounted || version != _version) return;
      setState(() {
        _roles = applyLocalRoleOrder(result[0] as List<RoleOption>, order);
        _groups = result[1] as List<ChatGroup>;
        _failed = false;
      });
    } catch (_) {
      if (mounted && version == _version) setState(() => _failed = true);
    } finally {
      if (version == _version) _loading = false;
      if (!_startupReported && widget.onReady != null) {
        if (mounted && version == _version) {
          await _prepareHomeImages();
          await WidgetsBinding.instance.endOfFrame;
          if (mounted && version == _version) {
            _startupReported = true;
            widget.onReady?.call();
          }
        }
      }
    }
  }

  Future<void> _prepareHomeImages() async {
    ImageProvider portrait(String name) {
      final bytes = RoleAvatarStore.images.value[name];
      if (bytes != null) {
        return ResizeImage.resizeIfNeeded(640, null, MemoryImage(bytes));
      }
      return ResizeImage.resizeIfNeeded(
          640,
          null,
          AssetImage(squareAvatarAsset(
              RoleAvatarStore.assets[name] ?? assistantAvatarAsset(name))));
    }

    final names = {
      ...?_roles?.take(6).map((r) => r.name),
      for (final group in _groups.take(2))
        ...group.activeMembers.map((m) => m.roleName),
    };
    final jobs = <Future<void>>[
      AssistantAvatar.precacheAvatars(context, names),
      for (final name in names)
        precacheImage(portrait(name), context, onError: (_, __) {}),
    ];
    await Future.wait(jobs)
        .timeout(const Duration(seconds: 5), onTimeout: () => []);
  }

  void _allPartners() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
          child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .65,
              child: Column(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
                    child: Row(children: [
                      const Expanded(
                          child: Text('我的搭子',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700))),
                      IconButton(
                          onPressed: () => Navigator.pop(sheet),
                          icon: const Icon(Icons.close_rounded))
                    ])),
                Expanded(
                    child: ListView(children: [
                  for (final role in _roles ?? <RoleOption>[])
                    ListTile(
                        leading: ClipOval(
                          child: AssistantAvatar(
                            role: role.name,
                            size: 44,
                            cornerRadius: 22,
                          ),
                        ),
                        title: Text(role.displayName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(role.cardDescription,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          Navigator.pop(sheet);
                          widget.onDetail(role);
                        })
                ]))
              ]))));

  Widget _quickActionBar() {
    Widget half({
      required Widget icon,
      required String title,
      required VoidCallback onTap,
    }) =>
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BingoTypography.itemTitle.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: HomePalette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: Color(0xFF6E5F55),
                  ),
                ],
              ),
            ),
          ),
        );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: HomePalette.recentSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: HomePalette.entryBorder.withValues(alpha: .7),
        ),
        boxShadow: HomePalette.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Row(
            children: [
              half(
                icon: const ClayGamepadIllustration(size: 36),
                title: '搭子小聚',
                onTap: widget.onEntertainment ?? widget.onAllGroups,
              ),
              Container(
                width: 1,
                height: 24,
                color: HomePalette.divider,
              ),
              half(
                icon: const ClayLightbulbIllustration(size: 36),
                title: '社区灵感',
                onTap: widget.onCommunity,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatRecentTime(DateTime date) {
    final local = date.toUtc().add(const Duration(hours: 8));
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final day = DateTime(local.year, local.month, local.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) {
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    if (today.difference(day).inDays == 1) return '昨天';
    return '${local.month}/${local.day}';
  }

  Widget _recentRow({
    required Widget avatar,
    required String name,
    required String preview,
    required String time,
    required int unread,
    required VoidCallback onTap,
    bool showDivider = true,
  }) =>
      RecentChatFeedback(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  avatar,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BingoTypography.itemTitle.copyWith(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: HomePalette.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              time,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF9C8E84),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ChatSticker.preview(preview),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF85756A),
                                ),
                              ),
                            ),
                            if (unread > 0) ...[
                              const SizedBox(width: 8),
                              UnreadBadge(
                                  count: unread, color: HomePalette.accent),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: Color(0xFF9C8E84),
                  ),
                ],
              ),
            ),
            if (showDivider)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 74,
                endIndent: 16,
                color: HomePalette.divider,
              ),
          ],
        ),
      );

  List<Widget> _recentChats() {
    final items = <({
      DateTime date,
      Widget avatar,
      String name,
      String preview,
      int unread,
      VoidCallback onTap,
    })>[];
    for (final g
        in _groups.where((g) => !g.archived && g.lastMessage != null)) {
      items.add((
        date: g.lastActivity,
        avatar: Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFF9ECE3),
          ),
          child: ClipOval(
            child: GroupAvatar(members: g.activeMembers, size: 46),
          ),
        ),
        name: g.name,
        preview: '${g.senderNameFor(g.lastMessage!)}：${g.lastMessage!.content}',
        unread: g.unread,
        onTap: () => widget.onOpenGroup(g),
      ));
    }
    for (final r in (_roles ?? <RoleOption>[])
        .where((r) => r.messageCount > 0 && !r.archived)) {
      items.add((
        date: r.lastMessageAt ?? DateTime(2000),
        avatar: Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFF9ECE3),
          ),
          child: ClipOval(
            child: AssistantAvatar(
              role: r.name,
              size: 46,
              cornerRadius: 23,
              closePortrait: true,
            ),
          ),
        ),
        name: r.displayName,
        preview: r.lastMessage ?? '和搭子聊聊吧',
        unread: r.unreadCount,
        onTap: () => widget.onChat(r),
      ));
    }
    items.sort((a, b) => b.date.compareTo(a.date));
    final top = items.take(2).toList();
    return [
      for (var i = 0; i < top.length; i++)
        _recentRow(
          avatar: top[i].avatar,
          name: top[i].name,
          preview: top[i].preview,
          time: _formatRecentTime(top[i].date),
          unread: top[i].unread,
          showDivider: i < top.length - 1,
          onTap: top[i].onTap,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final roles = _roles;
    final recent = _recentChats();
    return MainApricotBackdrop(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: HomePalette.accent,
          backgroundColor: HomePalette.recentSurface,
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (widget.showHeader)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: HomeGreeting(
                    nickname: widget.nickname,
                    onCreateRole: widget.onCreateRole,
                  ),
                ),
              if (roles == null && !_failed)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: HomePalette.accent),
                  ),
                )
              else if (roles == null)
                TextButton(onPressed: refresh, child: const Text('加载失败，点击重试'))
              else if (roles.isEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: HomePalette.action,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: widget.onCreateRole,
                    child: const Text('创建自己的第一位搭子'),
                  ),
                )
              else
                HomeCompanionCarousel(
                  key: ValueKey(
                    (widget.userId, roles.map((r) => r.id).join('|')),
                  ),
                  roles: roles,
                  active: widget.active,
                  headline: widget.showHeader ? '今天，想和谁一起？' : null,
                  onChat: widget.onChat,
                  onDetail: widget.onDetail,
                  onAll: _allPartners,
                ),
              _quickActionBar(),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: HomePalette.recentSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: HomePalette.entryBorder.withValues(alpha: .7),
                  ),
                  boxShadow: HomePalette.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: widget.onMessages,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 15, 16, 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '最近聊天',
                                style: BingoTypography.sectionTitle.copyWith(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: HomePalette.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (recent.isNotEmpty)
                      ...recent
                    else if (roles != null)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 18),
                        child: Text(
                          '最近的对话会显示在这里',
                          style: BingoTypography.caption,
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
