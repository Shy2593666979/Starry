import 'package:bingo/core/appearance/appearance_page.dart';
import 'package:bingo/core/appearance/chat_appearance.dart';
import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/bingo_confirm_dialog.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/group_chat/data/group_gateway.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:bingo/shared/widgets/user_avatar.dart';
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
          backgroundColor: ApricotScaffold.canvas,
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
    final yes = await showBingoConfirmDialog(context,
        title: '将${person.name}移出群聊？',
        message: '群内历史发言会保留，搭子的单聊不受影响。',
        confirmLabel: '移出',
        icon: Icons.person_remove_outlined,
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
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        backgroundColor: ApricotScaffold.canvas,
        builder: (sheetContext) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ApricotSplitHeader(
                          '群成员 (${_group.activeMembers.length}/8)',
                          action: _group.activeMembers.length < 8
                              ? '添加搭子'
                              : null,
                          top: 4,
                          bottom: 12,
                          onAction: _group.activeMembers.length < 8
                              ? () {
                                  Navigator.pop(sheetContext);
                                  _add();
                                }
                              : null),
                      ApricotPanel(
                          child: Column(children: [
                        for (var i = 0; i < _group.activeMembers.length; i++)
                          ApricotRow(
                              title: _group.activeMembers[i].name,
                              subtitle: '点击移出群聊',
                              leading: AssistantAvatar(
                                  role: _group.activeMembers[i].roleName,
                                  size: 44,
                                  cornerRadius: 22),
                              showChevron: false,
                              trailing: const Icon(
                                  Icons.remove_circle_outline_rounded,
                                  size: 18,
                                  color: ApricotScaffold.muted),
                              showDivider: true,
                              onTap: () {
                                final person = _group.activeMembers[i];
                                Navigator.pop(sheetContext);
                                _remove(person);
                              }),
                        ApricotRow(
                            title: '我',
                            subtitle: _group.humanName,
                            leading: UserAvatar(
                                size: 44,
                                avatarData: widget.userAvatarData,
                                username: _group.humanName),
                            showChevron: false,
                            showDivider: false),
                      ])),
                    ]))));
  }

  Future<void> _clear({bool destroy = false}) async {
    final yes = await showBingoConfirmDialog(context,
        title: destroy ? '解散群聊？' : '清空群聊记录？',
        message: destroy ? '群聊和群记忆将被删除，搭子与单聊仍会保留。' : '将停止当前回复，清空群消息和群记忆，无法恢复。',
        confirmLabel: '确认',
        icon: destroy
            ? Icons.group_remove_outlined
            : Icons.delete_outline_rounded,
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
          {String? subtitle, bool showDivider = true}) =>
      Column(children: [
        ListTile(
            title: Text(title, style: ApricotScaffold.rowTitleStyle),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            subtitle: subtitle == null
                ? null
                : Text(subtitle, style: ApricotScaffold.smallStyle),
            trailing: Transform.scale(
                scale: 0.82,
                alignment: Alignment.centerRight,
                child: CupertinoSwitch(
                    value: value,
                    activeTrackColor: ApricotScaffold.accent,
                    onChanged:
                        _saving ? null : (v) => _change({key: v}))),
            onTap: _saving ? null : () => _change({key: !value})),
        if (showDivider)
          const Divider(
              indent: 16,
              endIndent: 16,
              height: 1,
              thickness: 1,
              color: ApricotScaffold.line),
      ]);

  @override
  Widget build(BuildContext context) {
    final stackAvatars = <Widget>[
      for (final person in _group.activeMembers.take(4))
        AssistantAvatar(
            role: person.roleName, size: 36, cornerRadius: 18),
    ];
    return PopScope(
        canPop: !_saving,
        child: ApricotScaffold(
            appBar: AppBar(title: const Text('群聊信息'), centerTitle: true),
            body: AbsorbPointer(
                absorbing: _saving,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    children: [
                      ApricotPanel(
                          featured: true,
                          padding: const EdgeInsets.symmetric(
                              vertical: 21, horizontal: 14),
                          onTap: _manageMembers,
                          child: Column(children: [
                            ApricotAvatarStack(
                                avatars: stackAvatars, size: 36, overlap: 8),
                            const SizedBox(height: 10),
                            Text(_group.name,
                                textAlign: TextAlign.center,
                                style: ApricotScaffold.h1Style),
                            const SizedBox(height: 4),
                            Text(
                                '${_group.activeMembers.length} 位搭子 · 管理成员',
                                style: ApricotScaffold.smallStyle),
                          ])),
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Column(children: [
                        ApricotRow(
                            title: '群聊名称',
                            trailingText: _group.name,
                            onTap: _rename),
                        ApricotRow(
                            title: '查找聊天记录',
                            showDivider: false,
                            onTap: () => Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                    builder: (_) => _GroupSearch(
                                        group: _group,
                                        gateway: widget.gateway)))),
                      ])),
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Column(children: [
                        _switchTile('消息免打扰', _group.muted, 'muted'),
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
                                title: '聊天外观',
                                showDivider: false,
                                onTap: () => _appearance(2))),
                      ],
                      const SizedBox(height: 12),
                      ApricotPanel(
                          onTap: _clear,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: const Center(
                              child: Text('清空聊天记录',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: ApricotScaffold.danger)))),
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
                                    _switchTile('支持 @ 指定回复',
                                        _group.mentionsEnabled, 'mentions_enabled'),
                                    _switchTile('主动开启话题',
                                        _group.proactiveEnabled, 'proactive_enabled'),
                                    ApricotRow(
                                        title: _group.archived
                                            ? '会话已暂停，发消息后继续'
                                            : '暂停会话',
                                        showDivider: false,
                                        showChevron: !_group.archived,
                                        onTap: _group.archived
                                            ? null
                                            : () => _change({'archived': true})),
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
        .where(
            (m) => ('${m.name} ${m.content}').toLowerCase().contains(query))
        .toList();
    return ApricotScaffold(
        appBar: AppBar(title: const Text('查找聊天记录'), centerTitle: true),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      hintText: '搜索群聊内容或成员',
                      prefixIcon: Icon(Icons.search_rounded,
                          color: ApricotScaffold.searchHint)))),
          Expanded(
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                for (final m in filtered)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ApricotPanel(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name,
                                    style: ApricotScaffold.rowTitleStyle),
                                const SizedBox(height: 4),
                                Text(m.content,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: ApricotScaffold.paragraphStyle),
                              ]))),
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
