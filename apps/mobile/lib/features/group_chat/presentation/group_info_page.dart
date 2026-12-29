import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/shared/widgets/chat_record_row.dart';
import 'package:starry/core/appearance/appearance_page.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class GroupInfoPage extends StatefulWidget {
  const GroupInfoPage(
      {required this.group,
      required this.gateway,
      required this.roles,
      this.userAvatarData,
      this.appearanceStore,
      super.key});
  final ChatGroup group;
  final GroupGateway gateway;
  final RoleGateway roles;
  final String? userAvatarData;
  final AppearanceStore? appearanceStore;
  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  late ChatGroup _group = widget.group;
  bool _saving = false;

  Future<void> _change(Map<String, dynamic> data) async {
    setState(() => _saving = true);
    try {
      final group = await widget.gateway.updateGroup(_group.id, data);
      if (mounted) setState(() => _group = group);
    } catch (_) {
      if (mounted) showCenterToast(context, '设置未能保存，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _rename() async {
    final edit = TextEditingController(text: _group.name);
    final value = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('修改群聊名称'),
                content: TextField(controller: edit, maxLength: 20),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, edit.text.trim()),
                      child: const Text('保存'))
                ]));
    if (value != null && value.isNotEmpty) await _change({'name': value});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    edit.dispose();
  }

  Future<void> _add() async {
    try {
      final roles = await widget.roles.listRoles();
      if (!mounted) return;
      final current = _group.activeMembers.map((person) => person.id).toSet();
      final choices =
          roles.where((role) => !current.contains(role.id)).toList();
      final role = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          backgroundColor: TodayColors.of(context).paper,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          builder: (context) => SafeArea(
                  child: ListView(shrinkWrap: true, children: [
                const ListTile(
                    title: Text('添加搭子到群聊', style: ApricotScaffold.h3Style)),
                if (choices.isEmpty) const ListTile(title: Text('所有搭子都已经在群里了')),
                for (final person in choices)
                  ListTile(
                      leading: AssistantAvatar(
                          role: person.name, size: 40, cornerRadius: 20),
                      title: Text(person.displayName,
                          style: ApricotScaffold.rowTitleStyle),
                      onTap: () => Navigator.pop(context, person.id))
              ])));
      if (role != null) {
        final group = await widget.gateway.addGroupMembers(_group.id, [role]);
        if (mounted) setState(() => _group = group);
      }
    } catch (_) {
      if (mounted) showCenterToast(context, '添加失败，请确认群成员未超过 8 位');
    }
  }

  Future<void> _remove(GroupPerson person) async {
    final yes = await showStarryConfirmDialog(context,
        title: '将${person.name}移出「${_group.name}」？',
        message: '群内历史发言会保留，搭子的单聊不受影响。',
        confirmLabel: '移出群聊',
        destructive: true);
    if (yes == true) {
      try {
        final group =
            await widget.gateway.removeGroupMember(_group.id, person.id);
        if (mounted) setState(() => _group = group);
      } catch (_) {
        if (mounted) showCenterToast(context, '移出失败，请重试');
      }
    }
  }

  Future<void> _manageMembers() async {
    var managing = false;
    final c = TodayColors.of(context);
    final members = _group.activeMembers;
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: c.paper,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
        builder: (sheet) => StatefulBuilder(
            builder: (sheet, update) => SafeArea(
                child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(sheet).height * .76),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(children: [
                            Expanded(
                                child: Text('群成员 (${members.length}/8)',
                                    style: TextStyle(
                                        color: c.mainInk,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600))),
                            if (!managing && members.length < 8)
                              TextButton(
                                  onPressed: () {
                                    Navigator.pop(sheet);
                                    _add();
                                  },
                                  child: const Text('添加搭子')),
                            TextButton(
                                onPressed: () =>
                                    update(() => managing = !managing),
                                child: Text(managing ? '完成' : '管理'))
                          ])),
                      Flexible(
                          child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              child: ApricotPanel(
                                  child: Column(children: [
                                ApricotRow(
                                    title: _group.humanName,
                                    trailingText: '我',
                                    leading: UserAvatar(
                                        useAppFallback: true,
                                        size: 44,
                                        avatarData: widget.userAvatarData,
                                        username: _group.humanName),
                                    showChevron: false),
                                for (final person in members)
                                  ApricotRow(
                                      title: person.name,
                                      leading: AssistantAvatar(
                                          role: person.roleName,
                                          size: 44,
                                          cornerRadius: 22),
                                      showChevron: false,
                                      showDivider: person != members.last,
                                      trailing: managing
                                          ? Text('移出',
                                              style: TextStyle(color: c.danger))
                                          : null,
                                      onTap: managing
                                          ? () {
                                              Navigator.pop(sheet);
                                              _remove(person);
                                            }
                                          : null),
                              ]))))
                    ])))));
  }

  Future<void> _clear({bool destroy = false}) async {
    final yes = await showStarryConfirmDialog(context,
        title: destroy ? '解散「${_group.name}」？' : '清空群聊记录和群记忆？',
        message: destroy
            ? '群内有 ${_group.activeMembers.length} 位搭子。群聊和群记忆将被删除，无法恢复。搭子与单聊仍会保留。'
            : '将停止当前回复，清空群消息和群记忆，无法恢复。',
        confirmLabel: destroy ? '解散群聊' : '清空记录和记忆',
        destructive: true);
    if (yes != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.gateway.clearGroup(_group.id, destroy: destroy);
      if (mounted) {
        if (destroy) {
          Navigator.pop(context, true);
        } else {
          showCenterToast(context, '群聊记录已清空');
        }
      }
    } catch (_) {
      if (mounted) showCenterToast(context, '操作失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _appearance(int tab) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => AppearancePage(
              store: widget.appearanceStore!,
              roleId: 'group:${_group.id}',
              partnerName: _group.name,
              initialTab: tab)));

  Widget _switchTile(String title, bool value, String key,
      {String? subtitle, bool showDivider = true}) {
    final c = TodayColors.of(context);
    return Column(children: [
      ListTile(
          minTileHeight: 52,
          minLeadingWidth: 26,
          horizontalTitleGap: 12,
          leading: inkArt(
              switch (key) {
                'muted' => 'mini-mute',
                'pinned' => 'mini-pin',
                'read_aloud' => 'mini-speaker',
                _ => 'mini-bubble',
              },
              26),
          title: Text(title,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
          subtitle: subtitle == null
              ? null
              : Text(subtitle,
                  style: TextStyle(fontSize: 14, color: c.textSecondary)),
          trailing: Transform.scale(
              scale: 1,
              alignment: Alignment.centerRight,
              child: CupertinoSwitch(
                  value: value,
                  activeTrackColor: c.toggleOn,
                  onChanged: _saving ? null : (v) => _change({key: v}))),
          onTap: _saving ? null : () => _change({key: !value})),
      if (showDivider)
        Divider(
            indent: 0, endIndent: 0, height: 1, thickness: 1, color: c.divider),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
        canPop: !_saving,
        child: ApricotScaffold(
            appBar: AppBar(
                toolbarHeight: 66,
                leading: const BackButton(),
                title: const Text('群聊信息',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                centerTitle: true),
            body: AbsorbPointer(
                absorbing: _saving,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 20, 14, 28),
                    children: [
                      TodayGlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                        onTap: _rename,
                        child: Row(
                          children: [
                            TodayGroupAvatar(
                                members: _group.activeMembers, size: 86),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _group.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          TodayColors.of(context).textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '成员 ${_group.activeMembers.length} 人',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          TodayColors.of(context).textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TodayIcon(
                              TodaySymbol.chevronRight,
                              size: 21,
                              color: TodayColors.of(context).textPrimary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TodayGlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
                        onTap: _manageMembers,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '成员头像',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: TodayColors.of(context).textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 16,
                                    runSpacing: 10,
                                    children: [
                                      for (final person
                                          in _group.activeMembers.take(4))
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AssistantAvatar(
                                              role: person.roleName,
                                              size: 78,
                                              cornerRadius: 39,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              person.name,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: TodayColors.of(context)
                                                    .textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                                TodayIcon(
                                  TodaySymbol.chevronRight,
                                  size: 21,
                                  color: TodayColors.of(context).textPrimary,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Column(children: [
                        ApricotRow(
                            minHeight: 52,
                            verticalPadding: 9,
                            leading: inkArt('groups', 26),
                            title: '群聊名称',
                            trailingText: _group.name,
                            onTap: _rename),
                        _switchTile('消息免打扰', _group.muted, 'muted'),
                        ApricotRow(
                            minHeight: 52,
                            verticalPadding: 9,
                            leading: sketchIcon('search', 26),
                            title: '查找聊天记录',
                            showDivider: true,
                            onTap: () => Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                    builder: (_) => _GroupSearch(
                                        group: _group,
                                        gateway: widget.gateway)))),
                        ApricotRow(
                            minHeight: 52,
                            verticalPadding: 9,
                            leading: inkArt('mini-storage', 26),
                            title: '清空聊天记录',
                            onTap: _clear,
                            showDivider: false),
                      ])),
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Column(children: [
                        _switchTile('置顶聊天', _group.pinned, 'pinned'),
                        _switchTile('开启声音', _group.readAloud, 'read_aloud',
                            subtitle: '自动播放新回复'),
                        _switchTile(
                            '允许 AI 自由接话', _group.allowAiToAi, 'allow_ai_to_ai',
                            showDivider: false),
                      ])),
                      if (widget.appearanceStore != null) ...[
                        const SizedBox(height: 12),
                        ApricotPanel(
                            child: ApricotRow(
                                minHeight: 52,
                                verticalPadding: 9,
                                leading: inkArt('palette', 26),
                                title: '聊天外观',
                                showDivider: false,
                                onTap: () => _appearance(2))),
                      ],
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                  tilePadding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  title: const Text('更多设置',
                                      style: ApricotScaffold.rowValueStyle),
                                  children: [
                                    _switchTile(
                                        '支持 @ 指定回复',
                                        _group.mentionsEnabled,
                                        'mentions_enabled'),
                                    _switchTile(
                                        '主动开启话题',
                                        _group.proactiveEnabled,
                                        'proactive_enabled'),
                                    ApricotRow(
                                        minHeight: 52,
                                        verticalPadding: 9,
                                        title: _group.archived
                                            ? '会话已暂停，发消息后继续'
                                            : '暂停会话',
                                        showDivider: false,
                                        showChevron: !_group.archived,
                                        onTap: _group.archived
                                            ? null
                                            : () =>
                                                _change({'archived': true})),
                                  ]))),
                      const SizedBox(height: 16),
                      Center(
                          child: TextButton(
                              onPressed: () => _clear(destroy: true),
                              style: TextButton.styleFrom(
                                  foregroundColor: ApricotScaffold.muted,
                                  textStyle: ApricotScaffold.rowValueStyle),
                              child: const Text('解散群聊'))),
                    ]))));
  }
}

class _GroupSearch extends StatefulWidget {
  const _GroupSearch({required this.group, required this.gateway});
  final ChatGroup group;
  final GroupGateway gateway;
  @override
  State<_GroupSearch> createState() => _GroupSearchState();
}

class _GroupSearchState extends State<_GroupSearch> {
  final _focus = FocusNode();
  final _query = TextEditingController();
  final _messages = <GroupChatMessage>[];
  bool _loading = true, _failed = false, _more = false;
  int? _before;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _focus.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final items =
          await widget.gateway.groupMessages(widget.group.id, before: _before);
      if (mounted) {
        setState(() {
          final ids = _messages.map((m) => m.id).toSet();
          _messages.addAll(items.where((m) => ids.add(m.id)));
          _messages.sort((a, b) => b.seq.compareTo(a.seq));
          _more = items.isNotEmpty;
          if (items.isNotEmpty) {
            _before = items.map((m) => m.seq).reduce((a, b) => a < b ? a : b);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.text.trim().toLowerCase();
    final filtered = _messages
        .where((m) => ('${widget.group.senderNameFor(m)} ${m.content}')
            .toLowerCase()
            .contains(query))
        .toList();
    void reset() {
      setState(_query.clear);
      _focus.requestFocus();
    }

    return ApricotScaffold(
        appBar: AppBar(
            title: const Text('查找聊天记录',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            toolbarHeight: 66,
            centerTitle: true),
        bottomNavigationBar:
            query.isEmpty || MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : ApricotFooter(
                    bottom: 24,
                    child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                            onPressed: reset, child: const Text('重新搜索')))),
        body: Column(children: [
          ChatSearchHeader(
              input: _query,
              focus: _focus,
              onSearch: (_) => setState(() {}),
              reset: reset,
              count: query.isEmpty ? 0 : filtered.length,
              hint: '搜索群聊内容或成员'),
          Expanded(
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                  children: [
                if (filtered.isNotEmpty)
                  TodayGlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(children: [
                        for (final (index, m) in filtered.indexed)
                          ChatRecordRow(
                              title: widget.group.senderNameFor(m),
                              avatar: m.type == 'assistant'
                                  ? TodayCircleAvatar(
                                      role: widget.group.members
                                          .where((p) => p.id == m.roleId)
                                          .firstOrNull
                                          ?.roleName,
                                      size: 62)
                                  : ClipOval(
                                      child: UserAvatar(
                                          useAppFallback: true,
                                          username: m.name,
                                          avatarData: null,
                                          size: 62)),
                              preview: m.content,
                              time: m.createdAt,
                              query: query,
                              divider: index < filtered.length - 1,
                              onTap: () => showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  builder: (context) => SafeArea(
                                      child: SingleChildScrollView(
                                          padding: const EdgeInsets.all(24),
                                          child: SelectableText(m.content)))))
                      ])),
                if (filtered.isEmpty &&
                    _messages.isNotEmpty &&
                    !_loading &&
                    !_failed)
                  const Center(child: Text('当前已加载的记录中没有匹配内容')),
                if (!_loading && !_failed && _messages.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                          child: Text('还没有聊天记录',
                              style: ApricotScaffold.smallStyle))),
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (_failed)
                  TextButton(onPressed: _load, child: const Text('加载失败，重试')),
                if (!_loading && _more)
                  TextButton(onPressed: _load, child: const Text('加载更早的记录'))
              ]))
        ]));
  }
}
