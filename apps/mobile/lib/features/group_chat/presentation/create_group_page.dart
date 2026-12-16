import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/group_chat/data/group_gateway.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage(
      {required this.gateway,
      required this.roles,
      this.initialName = '快乐小窝',
      this.initialRoleIds,
      super.key});
  final GroupGateway gateway;
  final RoleGateway roles;
  final String initialName;
  final List<String>? initialRoleIds;
  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  late final _name = TextEditingController(text: widget.initialName);
  final _selected = <String>{};
  List<RoleOption>? _roles;
  bool _failed = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final roles = await widget.roles.listRoles();
      if (mounted) {
        setState(() {
          _roles = roles;
          _selected.addAll(
              widget.initialRoleIds ?? roles.take(4).map((role) => role.id));
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toggle(RoleOption role) {
    if (_saving) return;
    setState(() {
      if (_selected.contains(role.id)) {
        _selected.remove(role.id);
      } else if (_selected.length < 8) {
        _selected.add(role.id);
      } else {
        showCenterToast(context, '最多选择 8 位搭子');
      }
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _selected.length < 2) {
      showCenterToast(context, '请填写名称并选择至少两位搭子');
      return;
    }
    setState(() => _saving = true);
    try {
      final group = await widget.gateway.createGroup({
        'name': _name.text.trim(),
        'role_ids': _selected.toList(),
        'description': '一起分享生活、聊聊工作，记录每一个温暖的瞬间。',
        'cover': 'garden',
        'allow_ai_to_ai': true,
        'mentions_enabled': true,
        'proactive_enabled': true
      });
      if (mounted) Navigator.pop(context, group);
    } on ApiException catch (error) {
      if (mounted) showCenterToast(context, error.message);
    } catch (_) {
      if (mounted) showCenterToast(context, '群聊创建失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosenRoles = (_roles ?? const <RoleOption>[])
        .where((r) => _selected.contains(r.id))
        .toList();
    return PopScope(
        canPop: !_saving,
        child: ApricotScaffold(
            appBar: AppBar(title: const Text('创建群聊'), centerTitle: true),
            body: _roles == null
                ? Center(
                    child: _failed
                        ? TextButton(
                            onPressed: _load, child: const Text('加载失败，点击重试'))
                        : const CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      ApricotFieldBox(
                          label: '群聊名称',
                          child: TextField(
                              controller: _name,
                              maxLength: 20,
                              enabled: !_saving,
                              style: const TextStyle(
                                  fontSize: 15, color: ApricotScaffold.ink),
                              decoration: const InputDecoration(
                                  hintText: '给群聊起一个温暖的名字',
                                  counterText: '',
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none))),
                      const SizedBox(height: 12),
                      ApricotPanel(
                          featured: true,
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                          child: Column(children: [
                            if (chosenRoles.isNotEmpty)
                              Center(
                                  child: ApricotAvatarStack(
                                      avatars: [
                                        for (final r in chosenRoles.take(5))
                                          AssistantAvatar(
                                              role: r.name,
                                              size: 36,
                                              cornerRadius: 18),
                                      ],
                                      size: 36,
                                      overlap: 8))
                            else
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Text('请至少选择 2 位搭子',
                                      style: ApricotScaffold.smallStyle)),
                            ApricotSplitHeader(
                                '选择搭子 ${_selected.length}/8',
                                action: _selected.isNotEmpty ? '清空' : null,
                                top: 14,
                                bottom: 0,
                                onAction: _saving || _selected.isEmpty
                                    ? null
                                    : () => setState(_selected.clear)),
                          ])),
                      ApricotSplitHeader('我的搭子',
                          action: '${_roles!.length} 位'),
                      ApricotPanel(
                          child: Column(children: [
                        for (var i = 0; i < _roles!.length; i++)
                          Builder(builder: (_) {
                            final role = _roles![i];
                            final selected = _selected.contains(role.id);
                            return ApricotRow(
                                title: role.displayName,
                                subtitle: role.cardDescription,
                                leading: AssistantAvatar(
                                    role: role.name,
                                    size: 50,
                                    cornerRadius: 25),
                                trailing:
                                    ApricotRadioIndicator(selected: selected),
                                showChevron: false,
                                showDivider: i < _roles!.length - 1,
                                onTap: () => _toggle(role));
                          }),
                      ])),
                    ]),
            bottomNavigationBar: ApricotFooter(
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? '正在创建…' : '创建群聊'))))));
  }
}
