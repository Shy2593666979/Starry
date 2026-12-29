import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_style.dart';
import 'dart:async';
import 'dart:math' show Random;

import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/recent_chat_feedback.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/features/roles/data/local_role_order_store.dart';
import 'package:starry/features/roles/presentation/home_greeting.dart';
import 'package:starry/features/stickers/sticker.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:starry/shared/widgets/conversation_summary.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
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
  int _selectedIndex = 0;
  final _random = Random();

  int _pickIndex(int count, {int? skip}) {
    if (count <= 1) return 0;
    if (skip == null) return _random.nextInt(count);
    final index = _random.nextInt(count - 1);
    return index >= skip ? index + 1 : index;
  }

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
      _selectedIndex = 0;
      unawaited(refresh());
    } else if (!oldWidget.active && widget.active) {
      _selectedIndex = _pickIndex(_roles?.length ?? 0, skip: _selectedIndex);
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
      final ordered = applyLocalRoleOrder(result[0] as List<RoleOption>, order);
      setState(() {
        // Tab entry also refreshes the list. Keep the choice across reordering.
        final previous = _roles;
        final id = previous == null || previous.isEmpty
            ? null
            : previous[_selectedIndex].id;
        final index = ordered.indexWhere((role) => role.id == id);
        _selectedIndex = index < 0 ? _pickIndex(ordered.length) : index;
        _roles = ordered;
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
      final ink = InkPortrait.asset(name);
      if (ink != null) return AssetImage(ink);
      return ResizeImage.resizeIfNeeded(
          640,
          null,
          AssetImage(squareAvatarAsset(
              RoleAvatarStore.assets[name] ?? assistantAvatarAsset(name))));
    }

    final names = {
      if (_roles?.isNotEmpty == true) _roles![_selectedIndex].name,
      ...?_roles?.take(6).map((r) => r.name),
      for (final group in _groups.take(2))
        ...group.activeMembers.map((m) => m.roleName),
    };
    final jobs = <Future<void>>[
      InkPortrait.preload(context, names),
      for (final name in names)
        precacheImage(portrait(name), context, onError: (_, __) {}),
    ];
    await Future.wait(jobs)
        .timeout(const Duration(seconds: 5), onTimeout: () => []);
  }

  void _allPartners() {
    final c = TodayColors.of(context);
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: c.solidSurface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sheet) => SafeArea(
            child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .65,
                child: Column(children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 10, 10),
                      child: Row(children: [
                        Expanded(
                            child: Text('我的搭子',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary))),
                        IconButton(
                            onPressed: () => Navigator.pop(sheet),
                            icon: Icon(Icons.close_rounded,
                                color: c.textSecondary))
                      ])),
                  Expanded(
                      child: ListView(children: [
                    for (final role in _roles ?? <RoleOption>[])
                      ListTile(
                          leading: TodayCircleAvatar(
                            role: role.name,
                            size: 44,
                          ),
                          title: Text(role.displayName,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary)),
                          subtitle: Text(role.cardDescription,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textSecondary)),
                          onTap: () {
                            Navigator.pop(sheet);
                            widget.onDetail(role);
                          })
                  ]))
                ]))));
  }

  static String _heroTagline(RoleOption role) {
    final desc = role.description.trim();
    if (desc.isNotEmpty && desc != role.name) return desc;
    final card = role.cardDescription.trim();
    if (card.isNotEmpty && card != role.name) return card;
    return switch (role.name) {
      '女朋友' => '陪你等一场晚霞。',
      '男朋友' => '随时听你慢慢说完心事。',
      '闺蜜' => '陪你记录日常里的小确幸。',
      '老师' => '每天十分钟，轻松聊出好状态。',
      _ => '随时都在，想聊什么都可以。',
    };
  }

  static String _chatCta(RoleOption role) {
    return switch (role.name) {
      '女朋友' || '闺蜜' || '学姐' || '老师' => '和她聊聊',
      '男朋友' || '好兄弟' || '学长' || '邻家大叔' || '弟弟' => '和他聊聊',
      _ => '和TA聊聊',
    };
  }

  Widget _heroCard(RoleOption role) {
    final c = TodayColors.of(context);
    return Padding(
      key: ValueKey('companion-card-${role.id}'),
      padding: const EdgeInsets.only(top: 22),
      child: LayoutBuilder(builder: (context, constraints) {
        final portrait = (constraints.maxWidth * .44).clamp(0.0, 176.0);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: c.isDark ? c.cardPrimary : const Color(0xC7FFFEFA),
            border: Border.all(color: c.cardBorder, width: 1.2),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.onDetail(role),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 14, 18),
                child: Row(children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 148),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text(
                                    role.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 21,
                                      height: 1.2,
                                      fontWeight: FontWeight.w600,
                                      color: c.mainInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Padding(
                                    padding: EdgeInsets.only(bottom: 12),
                                    child: Icon(Icons.auto_awesome_rounded,
                                        size: 14, color: Color(0xfff5a625)))
                              ]),
                              const SizedBox(height: 8),
                              Text(
                                _heroTagline(role),
                                key: ValueKey('carousel-greeting-${role.id}'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.45,
                                  fontWeight: FontWeight.w400,
                                  color: c.subInk,
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: SketchLabel(_chatCta(role),
                                art: 'talk',
                                tint: const Color(0xffffe6ad),
                                onTap: () => widget.onChat(role)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ClipOval(
                    key: ValueKey('companion-portrait-${role.id}'),
                    child: TodayCompanionArt(
                      roleName: role.name,
                      width: portrait,
                      height: portrait,
                      fit: BoxFit.cover,
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      }),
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
  }) {
    final c = TodayColors.of(context);
    return RecentChatFeedback(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        decoration: showDivider
            ? BoxDecoration(
                border: StitchBorder(
                    c.isDark ? c.divider : const Color(0x443c6092)),
              )
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: ConversationSummaryView(
                name: name,
                preview: ChatSticker.preview(preview),
                time: time,
                status: unread > 0 ? TodayBadge(count: unread) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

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
        avatar: TodayGroupAvatar(members: g.activeMembers, size: 45),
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
        avatar: InkPortrait(role: r.name, size: 45),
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
    final c = TodayColors.of(context);
    final roles = _roles;
    final recent = _recentChats();
    final activeRole = (roles != null && roles.isNotEmpty)
        ? roles[_selectedIndex.clamp(0, roles.length - 1)]
        : null;

    return PaperBackdrop.tab(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primaryBg,
          backgroundColor: c.solidSurface,
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 138),
            children: [
              if (widget.showHeader)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: HomeGreeting(
                    nickname: widget.nickname,
                    onCreateRole: widget.onCreateRole,
                  ),
                ),
              if (roles == null && !_failed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: c.primaryBg),
                  ),
                )
              else if (roles == null)
                TextButton(onPressed: refresh, child: const Text('加载失败，点击重试'))
              else if (roles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: TodayPillButton(
                    primary: true,
                    label: '创建自己的第一位搭子',
                    onPressed: widget.onCreateRole,
                  ),
                )
              else ...[
                _heroCard(activeRole!),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 7),
                  child: SketchSection('我的搭子', 'friends',
                      action: '共 ${roles.length} 个', onTap: _allPartners),
                ),
                TodayCompanionStrip(
                  selectedIndex: _selectedIndex < 5 ? _selectedIndex : null,
                  items: [
                    for (final r in roles.take(5))
                      (id: r.id, roleName: r.name, displayName: r.displayName),
                  ],
                  onTap: (index) {
                    if (index == _selectedIndex) {
                      widget.onDetail(roles[index]);
                    } else {
                      setState(() => _selectedIndex = index);
                    }
                  },
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 7),
                child: SketchSection('最近聊天', 'talk', onTap: widget.onMessages),
              ),
              TodayGlassCard(
                radius: 19,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: recent.isNotEmpty
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: recent,
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          '最近的对话会显示在这里',
                          style: TextStyle(
                            fontSize: 13,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
