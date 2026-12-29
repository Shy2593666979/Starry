import 'package:starry/core/design/ink_menu.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/features/history/presentation/history_page.dart';
import 'package:starry/shared/widgets/tab_headers.dart';
import 'dart:async';
import 'dart:io';

import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/core/widgets/unread_badge.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/features/stickers/sticker.dart';
import 'package:starry/shared/widgets/conversation_summary.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';

typedef _Chat = ({RoleOption? role, ChatGroup? group, DateTime date, bool pin});

class MessagesPage extends StatefulWidget {
  const MessagesPage(
      {required this.gateway,
      required this.groups,
      required this.onRole,
      required this.onGroup,
      required this.onCreate,
      required this.onPartners,
      this.onCreateRole,
      this.onCommunity,
      this.onGroupInfo,
      this.onUnreadChanged,
      this.onReady,
      this.showCreateAction = true,
      super.key});
  final RoleGateway gateway;
  final GroupGateway groups;
  final Future<void> Function(RoleOption) onRole;
  final Future<void> Function(ChatGroup) onGroup;
  final Future<void> Function(ChatGroup)? onGroupInfo;
  final ValueChanged<int>? onUnreadChanged;
  final VoidCallback onCreate, onPartners;
  final VoidCallback? onReady;
  final VoidCallback? onCreateRole, onCommunity;
  final bool showCreateAction;
  @override
  State<MessagesPage> createState() => MessagesPageState();
}

class MessagesPageState extends State<MessagesPage> {
  bool _startupReported = false;
  List<RoleOption> _roles = [];
  List<ChatGroup> _groups = [];
  bool _opening = false, _busy = false;
  bool _rolesLoading = false, _groupsLoading = false;
  String? _roleError, _groupError;
  final bool _pinsExpanded = true;
  // 0 = 全部, 3 = 未读, 1 = 单聊, 2 = 群聊
  int _filter = 0;
  String _query = '';
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _newButtonKey = GlobalKey();
  final _readSnapshots = <String, ({DateTime date, int count})>{};

  int _unreadCount(String key, DateTime date, int count) {
    final read = _readSnapshots[key];
    return read != null &&
            (date.isBefore(read.date) ||
                (date.isAtSameMomentAs(read.date) && count <= read.count))
        ? 0
        : count;
  }

  int _itemUnread(_Chat item) {
    final role = item.role, group = item.group;
    return _unreadCount(role != null ? 'role:${role.id}' : 'group:${group!.id}',
        item.date, role?.unreadCount ?? group!.unread);
  }

  int get _totalUnread =>
      _roles.where((r) => !r.muted).fold<int>(
          0,
          (sum, r) =>
              sum +
              _unreadCount('role:${r.id}', r.lastMessageAt ?? DateTime(2000),
                  r.unreadCount)) +
      _groups.where((g) => !g.muted).fold<int>(
          0,
          (sum, g) =>
              sum + _unreadCount('group:${g.id}', g.lastActivity, g.unread));

  void markRoleRead(RoleOption role, {DateTime? through}) {
    if (!mounted) return;
    setState(() {
      final date = role.lastMessageAt ?? DateTime(2000);
      _readSnapshots['role:${role.id}'] = (
        date: through != null && through.isAfter(date) ? through : date,
        count: role.unreadCount
      );
    });
    _notifyUnread();
  }

  void _notifyUnread() {
    widget.onUnreadChanged?.call(_totalUnread);
  }

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void showChats({bool search = false}) {
    setState(() {
      _filter = 0;
      _query = '';
      _searchController.clear();
    });
    if (search) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
    refresh();
  }

  void onlyGroups() {
    showChats();
    setState(() => _filter = 2);
  }

  Future<void>? _roleRequest, _groupRequest;

  Future<void> refresh() => _refresh(roles: true, groups: true);

  Future<void> _refresh({required bool roles, required bool groups}) async {
    if (!mounted) return;
    await Future.wait<void>([
      if (roles)
        _roleRequest ??= _loadSection(
          fetch: widget.gateway.listRoles,
          apply: (rows) => _roles =
              rows.where((r) => r.messageCount > 0 && !r.archived).toList(),
          status: (loading, error) {
            _rolesLoading = loading;
            _roleError = error;
          },
        ).whenComplete(() => _roleRequest = null),
      if (groups)
        _groupRequest ??= _loadSection(
          fetch: widget.groups.listGroups,
          apply: (rows) => _groups = rows.where((g) => !g.archived).toList(),
          status: (loading, error) {
            _groupsLoading = loading;
            _groupError = error;
          },
        ).whenComplete(() => _groupRequest = null),
    ]);
    if (mounted && !_startupReported && widget.onReady != null) {
      _startupReported = true;
      try {
        await InkPortrait.preload(context, [
          ..._roles.take(8).map((role) => role.name),
          for (final group in _groups.take(4))
            ...group.activeMembers.map((member) => member.roleName),
        ]);
      } finally {
        if (mounted) widget.onReady?.call();
      }
    }
  }

  // A failed request must not erase a successful sibling or an earlier snapshot.
  Future<void> _loadSection<T>({
    required Future<List<T>> Function() fetch,
    required void Function(List<T>) apply,
    required void Function(bool, String?) status,
  }) async {
    setState(() => status(true, null));
    try {
      final rows = await fetch();
      if (!mounted) return;
      setState(() {
        apply(rows);
        status(false, null);
      });
    } catch (error) {
      if (mounted) setState(() => status(false, _failureReason(error)));
      return;
    }
    _notifyUnread();
  }

  String _failureReason(Object error) => switch (error) {
        ApiException(statusCode: 401) => '登录已过期，请重新登录',
        ApiException(statusCode: 403) => '暂无访问权限',
        ApiException(statusCode: 429) => '请求频繁，请稍后重试',
        ApiException(statusCode: final int code) => '服务请求失败（$code）',
        TimeoutException() => '连接超时',
        IOException() => '网络连接异常',
        FormatException() || TypeError() => '返回的数据格式异常',
        _ => '暂时无法更新',
      };

  Widget _failureNotice(String label, String reason,
      {required bool roles, required bool groups}) {
    final c = TodayColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(Icons.info_outline_rounded, size: 18, color: c.textSecondary),
        const SizedBox(width: 8),
        Expanded(
            child: Text('$label · $reason',
                style: TextStyle(fontSize: 13, color: c.textPrimary))),
        TextButton(
          onPressed: () => _refresh(roles: roles, groups: groups),
          child: Text('重试', style: TextStyle(color: c.accent)),
        ),
      ]),
    );
  }

  Future<void> _open(_Chat item) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _openingId = item.role?.id ?? item.group!.id;
    });
    try {
      if (item.role != null) {
        await widget.onRole(item.role!);
      } else {
        await widget.onGroup(item.group!);
        if (mounted) {
          final group = item.group!;
          setState(() {
            _readSnapshots['group:${group.id}'] =
                (date: group.lastActivity, count: group.unread);
          });
          _notifyUnread();
        }
      }
    } catch (_) {
      if (mounted) showCenterToast(context, '聊天暂时无法打开，请重试');
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
          _openingId = null;
        });
        unawaited(refresh());
      }
    }
  }

  String? _openingId;

  Future<void> _apply(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await refresh();
    } catch (_) {
      if (mounted) showCenterToast(context, '操作未成功，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _settings(_Chat item, {bool? pinned, bool? muted}) async {
    if (item.group != null) {
      await widget.groups.updateGroup(item.group!.id, {
        if (pinned != null) 'pinned': pinned,
        if (muted != null) 'muted': muted
      });
    } else {
      final gateway = widget.gateway;
      final id = item.role!.conversationId;
      if (gateway is! ChatInfoGateway || id == null) {
        throw StateError('Missing conversation');
      }
      await (gateway as ChatInfoGateway)
          .updateChatSettings(id, pinned: pinned, muted: muted);
    }
  }

  Future<void> _read(_Chat item) async {
    if (item.group != null) {
      await widget.groups
          .readGroup(item.group!.id, item.group!.lastMessage?.seq ?? 0);
    } else {
      final gateway = widget.gateway;
      final id = item.role!.conversationId;
      if (gateway is! RoleConversationGateway || id == null) {
        throw StateError('Missing conversation');
      }
      await (gateway as RoleConversationGateway).markConversationRead(id);
    }
  }

  Future<void> _remove(_Chat item) async {
    final yes = await showStarryConfirmDialog(context,
        title: '移出列表？',
        message: '仅从消息列表移除，保留搭子、群聊和聊天记录。产生新消息后会再次显示。',
        confirmLabel: '移出列表');
    if (yes != true || !mounted) return;
    await _apply(() async {
      if (item.group != null) {
        await widget.groups.updateGroup(item.group!.id, {'archived': true});
      } else {
        final gateway = widget.gateway;
        final id = item.role!.conversationId;
        if (gateway is! ConversationListGateway || id == null) {
          throw StateError('Missing conversation');
        }
        await (gateway as ConversationListGateway).archiveConversation(id);
      }
    });
  }

  void _actions(_Chat item) {
    if (_busy) return;
    final c = TodayColors.of(context);
    final muted = item.role?.muted ?? item.group!.muted;
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (sheet) {
          void run(Future<void> Function() action) {
            Navigator.pop(sheet);
            _apply(action);
          }

          return InkMenuSurface(
              child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Row(children: [
                              _avatar(item, 52),
                              const SizedBox(width: 13),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(_name(item),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                            color: c.textPrimary)),
                                    const SizedBox(height: 4),
                                    Text(
                                        item.group == null
                                            ? item.role!.typeLabel
                                            : '群聊 · ${item.group!.activeMembers.length} 位搭子',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: c.textSecondary))
                                  ])),
                              IconButton(
                                  tooltip: '关闭会话操作',
                                  style: IconButton.styleFrom(
                                      backgroundColor: c.buttonBg),
                                  onPressed: () => Navigator.pop(sheet),
                                  icon: Icon(Icons.close_rounded,
                                      color: c.textSecondary))
                            ]),
                            const SizedBox(height: 18),
                            TodayGlassCard(
                                radius: 23,
                                blur: false,
                                child: Column(children: [
                                  _actionRow(
                                      const _ConversationIcon(_ActionArt.pin),
                                      item.pin ? '取消置顶' : '置顶聊天',
                                      onTap: () => run(() =>
                                          _settings(item, pinned: !item.pin))),
                                  _actionRow(
                                      const _ConversationIcon(_ActionArt.mail),
                                      '标记为已读',
                                      onTap: () => run(() => _read(item))),
                                  _actionRow(
                                      const _ConversationIcon(_ActionArt.mute),
                                      '消息免打扰',
                                      onTap: () => run(
                                          () => _settings(item, muted: !muted)),
                                      trailing: TodaySwitch(
                                          value: muted,
                                          onChanged: (value) => run(() =>
                                              _settings(item, muted: value)))),
                                  if (item.group != null)
                                    _actionRow(inkArt('groups', 32), '查看群成员',
                                        onTap: () async {
                                      Navigator.pop(sheet);
                                      if (widget.onGroupInfo != null) {
                                        await widget.onGroupInfo!(item.group!);
                                        await refresh();
                                      } else {
                                        _members(item.group!);
                                      }
                                    }),
                                  _actionRow(
                                      Icon(Icons.archive_outlined,
                                          color: c.tagFg, size: 26),
                                      '移出列表',
                                      color: c.tagFg,
                                      divider: false, onTap: () {
                                    Navigator.pop(sheet);
                                    _remove(item);
                                  })
                                ]))
                          ])))));
        });
  }

  void _members(ChatGroup group) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            for (final member in group.activeMembers)
              ListTile(
                  leading: TodayCircleAvatar(role: member.roleName, size: 42),
                  title: Text(member.name))
          ])));

  Widget _actionRow(Widget leading, String text,
      {required VoidCallback onTap,
      Widget? trailing,
      Color? color,
      bool divider = true}) {
    final c = TodayColors.of(context);
    final effective = color ?? c.textPrimary;
    return Column(children: [
      ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          minTileHeight: 56,
          minLeadingWidth: 32,
          horizontalTitleGap: 12,
          leading:
              SizedBox.square(dimension: 32, child: Center(child: leading)),
          titleAlignment: ListTileTitleAlignment.center,
          title: Text(text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 16, fontWeight: FontWeight.w500, color: effective)),
          trailing: trailing,
          onTap: onTap),
      if (divider)
        Padding(
            padding: const EdgeInsets.only(left: 60, right: 16),
            child: DecoratedBox(
                decoration: BoxDecoration(
                    border: StitchBorder(
                        c.isDark ? c.divider : const Color(0x443c6092))),
                child: const SizedBox(width: double.infinity, height: 1)))
    ]);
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
              child: Tooltip(
                message: '搜索聊天',
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onTapOutside: (_) => _searchFocus.unfocus(),
                  onChanged: (value) => setState(() => _query = value.trim()),
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: c.mainInk,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    hintText: '搜索搭子或聊天记录',
                    hintMaxLines: 1,
                    hintStyle: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w400,
                      color: c.isDark ? c.subInk : const Color(0xFF263E5E),
                    ),
                    suffixIconConstraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: '退出搜索',
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.cancel_rounded,
                                size: 18, color: c.textSecondary),
                            onPressed: () {
                              _searchFocus.unfocus();
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterTabs() {
    final unread = _totalUnread;
    final tabs = [
      (0, '全部'),
      (3, unread > 0 ? '未读\u2009$unread' : '未读'),
      (1, '单聊'),
      (2, '群聊'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 9, bottom: 7),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: _filter == tabs[i].$1,
                child: InkWell(
                  onTap: () => setState(() => _filter = tabs[i].$1),
                  borderRadius: BorderRadius.circular(12),
                  child: InkFilterLabel(tabs[i].$2,
                      selected: _filter == tabs[i].$1),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    var items = <_Chat>[
      if (_filter != 2)
        for (final role in _roles)
          if (role.displayName.contains(_query) ||
              (role.lastMessage?.contains(_query) ?? false))
            (
              role: role,
              group: null,
              date: role.lastMessageAt ?? DateTime(2000),
              pin: role.pinned
            ),
      if (_filter != 1)
        for (final group in _groups)
          if (group.name.contains(_query) ||
              (group.lastMessage?.content.contains(_query) ?? false))
            (
              role: null,
              group: group,
              date: group.lastActivity,
              pin: group.pinned
            )
    ]..sort((a, b) => b.date.compareTo(a.date));

    if (_filter == 3) {
      items = items.where((item) => _itemUnread(item) > 0).toList();
    }

    final roleError = _filter == 2 ? null : _roleError;
    final groupError = _filter == 1 ? null : _groupError;
    final loading =
        (_filter != 2 && _rolesLoading) || (_filter != 1 && _groupsLoading);
    final hasError = roleError != null || groupError != null;
    final pinned = items.where((item) => item.pin).toList();
    final recent = items.where((item) => !item.pin).toList();
    final ordered = [
      if (_pinsExpanded) ...pinned,
      ...recent,
    ];

    return PaperBackdrop.tab(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primaryBg,
          backgroundColor: c.solidSurface,
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 138),
            children: [
              SearchHeader(
                  search: _searchBar(),
                  tooltip: '新建',
                  buttonKey: _newButtonKey,
                  onCreate: widget.showCreateAction ? _newMenu : null),
              _filterTabs(),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child:
                      LinearProgressIndicator(minHeight: 2, color: c.primaryBg),
                ),
              TodayGlassCard(
                key: const ValueKey('conversation-list-sheet'),
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (roleError != null && roleError == groupError)
                    _failureNotice('单聊和群聊', roleError,
                        roles: true, groups: true)
                  else ...[
                    if (roleError != null)
                      _failureNotice('单聊', roleError,
                          roles: true, groups: false),
                    if (groupError != null)
                      _failureNotice('群聊', groupError,
                          roles: false, groups: true),
                  ],
                  if (items.isEmpty && !hasError && !loading)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(children: [
                        Text(
                            _query.isEmpty
                                ? (_filter == 3
                                    ? '暂无未读消息'
                                    : _filter == 2
                                        ? '还没有群聊'
                                        : '还没有最近的对话')
                                : '没有找到相关聊天',
                            style: TextStyle(color: c.textSecondary)),
                        TextButton(
                            onPressed: _filter == 2
                                ? widget.onCreate
                                : widget.onPartners,
                            child: Text(_filter == 2 ? '创建群聊' : '找搭子聊聊')),
                      ]),
                    )
                  else
                    for (var i = 0; i < ordered.length; i++)
                      _tile(ordered[i], showDivider: i < ordered.length - 1),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _newMenu() async {
    final box = _newButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final media = MediaQuery.of(context);
    final top = (box.localToGlobal(Offset.zero).dy + box.size.height + 8)
        .clamp(media.padding.top + 8, media.size.height - 100)
        .toDouble();
    final value = await showGeneralDialog<String>(
        context: context,
        barrierDismissible: true,
        barrierLabel: '关闭新建菜单',
        barrierColor: const Color(0x42213150),
        transitionDuration: const Duration(milliseconds: 160),
        transitionBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
                scale: Tween<double>(begin: .96, end: 1).animate(animation),
                alignment: Alignment.topRight,
                child: child)),
        pageBuilder: (dialogContext, _, __) => Stack(children: [
              Positioned(
                  top: top,
                  right: 18,
                  width: (media.size.width - 36).clamp(0, 300).toDouble(),
                  child: InkMenuSurface(
                    anchored: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxHeight: (media.size.height -
                                  top -
                                  media.padding.bottom -
                                  12)
                              .clamp(0.0, double.infinity)),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          for (final item in const [
                            ('group', '创建群聊', '和多个 AI 搭子一起聊天', 'groups'),
                            ('role', '创建搭子', '定制你的专属 AI 搭子', 'people'),
                            ('history', '聊天记录', '按时间查看单聊和群聊', 'doc'),
                            ('community', '从社区添加', '发现更多有趣的搭子', 'tab3'),
                          ])
                            InkMenuRow(
                                title: item.$2,
                                subtitle: item.$3,
                                art: item.$4,
                                last: item.$1 == 'community',
                                onTap: () =>
                                    Navigator.pop(dialogContext, item.$1)),
                        ]),
                      ),
                    ),
                  ))
            ]));
    if (!mounted) return;
    switch (value) {
      case 'group':
        widget.onCreate();
      case 'role':
        (widget.onCreateRole ?? widget.onPartners)();
      case 'history':
        await Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (page) => HistoryPage.fromChats(onStart: () {
                  Navigator.pop(page);
                  widget.onPartners();
                }, loadItems: () async {
                  await refresh();
                  if (!mounted) return <HistoryItem>[];
                  if (_roles.isEmpty &&
                      _groups.isEmpty &&
                      (_roleError != null || _groupError != null)) {
                    throw StateError('加载失败');
                  }
                  final chats = <_Chat>[
                    for (final r in _roles)
                      (
                        role: r,
                        group: null,
                        date: r.lastMessageAt ?? DateTime(1970),
                        pin: r.pinned
                      ),
                    for (final g in _groups)
                      (
                        role: null,
                        group: g,
                        date: g.lastActivity,
                        pin: g.pinned
                      ),
                  ]..sort((a, b) => b.date.compareTo(a.date));
                  return [
                    for (final item in chats)
                      (
                        title: item.role?.displayName ?? item.group!.name,
                        preview: _preview(item),
                        time: item.date,
                        avatar: _avatar(item, 62),
                        open: () {
                          Navigator.pop(page);
                          unawaited(_open(item));
                        }
                      )
                  ];
                })));
      case 'community':
        (widget.onCommunity ?? widget.onPartners)();
    }
  }

  String _name(_Chat item) => item.role?.displayName ?? item.group!.name;

  Widget _avatar(_Chat item, double size) => item.role != null
      ? InkPortrait(role: item.role!.name, size: size)
      : TodayGroupAvatar(members: item.group!.activeMembers, size: size);

  String _preview(_Chat item) {
    final role = item.role, group = item.group;
    final preview = role != null
        ? role.lastMessage ?? '和搭子打个招呼吧'
        : group!.lastMessage == null
            ? '和搭子们打个招呼吧'
            : '${group.senderNameFor(group.lastMessage!)}：${ChatSticker.preview(group.lastMessage!.content)}';
    return ChatSticker.preview(preview);
  }

  Widget _tile(_Chat item, {bool showDivider = true}) {
    final c = TodayColors.of(context);
    final role = item.role, group = item.group;
    final unread = _itemUnread(item);
    final muted = role?.muted ?? group!.muted;
    final preview = _preview(item);
    return Material(
        key: ValueKey('chat-${role?.id ?? group!.id}'),
        color: _openingId == (role?.id ?? group!.id)
            ? c.navSelected
            : Colors.transparent,
        child: InkWell(
            onTap: () => _open(item),
            onLongPress: () => _actions(item),
            child: Container(
              constraints: const BoxConstraints(minHeight: 66),
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: showDivider
                  ? BoxDecoration(
                      border: StitchBorder(
                          c.isDark ? c.divider : const Color(0x443c6092)),
                    )
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _avatar(item, 52),
                  const SizedBox(width: 11),
                  Expanded(
                    child: ConversationSummaryView(
                      nameWeight:
                          role != null ? FontWeight.w600 : FontWeight.w500,
                      name: _name(item),
                      preview: preview,
                      time: _time(item.date),
                      mentioned: (group?.unreadMentions ?? 0) > 0,
                      status: unread > 0
                          ? UnreadBadge(count: unread)
                          : item.pin || muted
                              ? Icon(
                                  muted
                                      ? Icons.notifications_off_outlined
                                      : Icons.push_pin_outlined,
                                  size: 13,
                                  color: c.subInk)
                              : null,
                    ),
                  ),
                ],
              ),
            )));
  }
}

String _time(DateTime date) {
  final local = date.toUtc().add(const Duration(hours: 8));
  final now = DateTime.now().toUtc().add(const Duration(hours: 8));
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) {
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
  if (today.difference(day).inDays == 1) return '昨天';
  return local.year == now.year
      ? '${local.month}/${local.day}'
      : '${local.year}/${local.month}/${local.day}';
}

enum _ActionArt { pin, mail, mute }

class _ConversationIcon extends StatelessWidget {
  const _ConversationIcon(this.art);
  final _ActionArt art;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: const Size.square(28), painter: _ConversationIconPainter(art));
}

class _ConversationIconPainter extends CustomPainter {
  const _ConversationIconPainter(this.art);
  final _ActionArt art;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0xff192e55)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.35;
    void wash(Path path, int light, int shade) {
      canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(light), Color(shade)],
            ).createShader(path.getBounds()));
      canvas.drawPath(path, pen);
    }

    final glint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xcaffffff);
    switch (art) {
      case _ActionArt.pin:
        canvas.translate(14, 14);
        canvas.rotate(.56);
        wash(
            Path()
              ..moveTo(-1.7, 4)
              ..lineTo(-.6, 14)
              ..quadraticBezierTo(0, 17, .7, 14)
              ..lineTo(1.7, 4)
              ..close(),
            0xfff1f7ff,
            0xff91b4e9);
        wash(
            Path()
              ..moveTo(-5.6, -9)
              ..lineTo(-5.8, -2)
              ..cubicTo(-9, -.8, -10, 3.9, -7.4, 4.2)
              ..quadraticBezierTo(0, 4.7, 7.6, 4.2)
              ..cubicTo(10, 4, 9, -.7, 5.8, -2)
              ..lineTo(5.5, -9)
              ..close(),
            0xffd6f2ff,
            0xff89bdfc);
        canvas.drawLine(
            const Offset(-5.6, -2),
            const Offset(5.6, -2),
            Paint()
              ..color = const Color(0x904976bc)
              ..strokeWidth = 1.1);
        wash(
            Path()
              ..addRRect(RRect.fromLTRBR(
                  -7.7, -13, 7.7, -8, const Radius.circular(2.5))),
            0xffcef1ff,
            0xff7ab9fb);
        canvas.drawLine(
            const Offset(-5, -11.2), const Offset(-1.5, -11.2), glint);
      case _ActionArt.mail:
        wash(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(1.3, 4, 26.7, 24, const Radius.circular(4))),
            0xffffffff,
            0xffe6f3ff);
        canvas.drawPath(
            Path()
              ..moveTo(2.6, 22.4)
              ..lineTo(10.6, 14)
              ..moveTo(25.5, 22.6)
              ..lineTo(17.2, 14),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.15
              ..color = const Color(0xff809eca));
        wash(
            Path()
              ..moveTo(1.4, 7.9)
              ..quadraticBezierTo(1.6, 4, 5.6, 4)
              ..lineTo(22.6, 4)
              ..quadraticBezierTo(26.4, 4.1, 26.6, 8)
              ..lineTo(16.5, 15.5)
              ..quadraticBezierTo(14, 17.4, 11.4, 15.5)
              ..close(),
            0xffd7f1ff,
            0xff90c6ff);
        canvas.drawLine(const Offset(5, 6.2), const Offset(11, 6.2), glint);
      case _ActionArt.mute:
        wash(
            Path()
              ..addOval(const Rect.fromLTWH(11.2, 1.3, 5.6, 6))
              ..addOval(const Rect.fromLTWH(10.6, 19, 6.8, 7.3)),
            0xffebe5ff,
            0xffa793f1);
        wash(
            Path()
              ..moveTo(5.5, 13.7)
              ..cubicTo(5.4, 8.4, 7.5, 4.2, 14, 4.2)
              ..cubicTo(20.6, 4, 22.7, 8.4, 22.5, 14)
              ..quadraticBezierTo(22.5, 16, 24.7, 18.8)
              ..quadraticBezierTo(26.8, 22.2, 22.6, 22.2)
              ..lineTo(5.1, 22.2)
              ..quadraticBezierTo(1.3, 22.2, 3.4, 18.8)
              ..quadraticBezierTo(5.5, 16.4, 5.5, 13.7)
              ..close(),
            0xfff2ecff,
            0xffb19af6);
        canvas.drawLine(const Offset(8.5, 11.8), const Offset(9.7, 8.9), glint);
        for (final (width, color) in [(4.2, 0xff192e55), (1.8, 0xffe0d3ff)]) {
          canvas.drawLine(
              const Offset(4, 24),
              const Offset(24, 3.6),
              Paint()
                ..strokeCap = StrokeCap.round
                ..strokeWidth = width
                ..color = Color(color));
        }
    }
  }

  @override
  bool shouldRepaint(_ConversationIconPainter oldDelegate) =>
      oldDelegate.art != art;
}
