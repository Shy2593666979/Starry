import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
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
    return PopScope(
        canPop: !_saving,
        child: ApricotScaffold(
            appBar: AppBar(
                leading: BackButton(
                    onPressed:
                        _saving ? null : () => Navigator.maybePop(context)),
                toolbarHeight: 66,
                title: const Text('创建群聊',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                centerTitle: true),
            body: _roles == null
                ? Center(
                    child: _failed
                        ? TextButton(
                            onPressed: _load, child: const Text('加载失败，点击重试'))
                        : const CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                    children: [
                        const TodayPageHero(
                          subtitleSize: 19,
                          fontSize: 35,
                          top: 16,
                          title: '创建群聊',
                          subtitle: '邀请朋友一起加入群聊。',
                          bottom: 22,
                        ),
                        TodayGlassCard(
                            radius: 22,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 1),
                            child: Row(children: [
                              Text('群名',
                                  style: ApricotScaffold.rowTitleStyle
                                      .copyWith(fontSize: 19)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: TextField(
                                      textAlign: TextAlign.right,
                                      controller: _name,
                                      maxLength: 20,
                                      enabled: !_saving,
                                      style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w600,
                                          color: TodayColors.of(context)
                                              .textSecondary),
                                      decoration: const InputDecoration(
                                          hintText: '给群聊起一个温暖的名字',
                                          counterText: '',
                                          filled: false,
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                              vertical: 12),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none))),
                              const SizedBox(width: 6),
                              const Icon(Icons.chevron_right_rounded, size: 20)
                            ])),
                        const SizedBox(height: 18),
                        ApricotSplitHeader('选择成员 ${_selected.length}/8',
                            leading: inkArt('groups', 30),
                            action: _selected.isNotEmpty ? '清空' : '至少选择 2 位',
                            top: 4,
                            bottom: 10,
                            onAction: _saving || _selected.isEmpty
                                ? null
                                : () => setState(_selected.clear)),
                        ApricotPanel(
                            child: Column(children: [
                          for (var i = 0; i < _roles!.length; i++)
                            Builder(builder: (context) {
                              final c = TodayColors.of(context);
                              final role = _roles![i];
                              final selected = _selected.contains(role.id);
                              return ApricotRow(
                                  verticalPadding: 5,
                                  minHeight: 65,
                                  titleStyle: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary),
                                  title: role.displayName,
                                  leading: AssistantAvatar(
                                      role: role.name,
                                      size: 54,
                                      cornerRadius: 27),
                                  trailing: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(7),
                                      color: selected
                                          ? c.primaryBg
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: selected
                                            ? c.primaryBg
                                            : c.textSecondary
                                                .withValues(alpha: 0.45),
                                        width: 1.6,
                                      ),
                                    ),
                                    child: selected
                                        ? const Center(
                                            child: TodayIcon(
                                              TodaySymbol.check,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                          )
                                        : null,
                                  ),
                                  showChevron: false,
                                  showDivider: i < _roles!.length - 1,
                                  onTap: () => _toggle(role));
                            }),
                        ])),
                      ]),
            bottomNavigationBar: ApricotFooter(
                bottom: 24,
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? '正在创建…' : '创建群聊'))))));
  }
}
