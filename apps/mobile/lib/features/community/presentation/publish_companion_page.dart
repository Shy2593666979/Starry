import 'dart:convert';
import 'dart:math';

import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/community/data/community_gateway.dart';
import 'package:bingo/features/community/presentation/community_widgets.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';

class PublishCompanionPage extends StatefulWidget {
  const PublishCompanionPage(
      {required this.gateway,
      required this.roleGateway,
      this.initialRole,
      super.key});
  final CommunityGateway gateway;
  final RoleGateway roleGateway;
  final RoleOption? initialRole;
  @override
  State<PublishCompanionPage> createState() => _PublishCompanionPageState();
}

class _PublishCompanionPageState extends State<PublishCompanionPage> {
  final _introduction = TextEditingController();
  final _title = TextEditingController();
  final _tags = <String>{'治愈陪伴', '日常聊天'};
  final _form = GlobalKey<FormState>();
  String _requestId = '';
  String? _submittedContent;
  List<RoleOption>? _roles;
  RoleOption? _selected;
  bool _failed = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialRole;
    _newRequest();
    _load();
  }

  void _newRequest() {
    _requestId =
        '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final roles = await widget.roleGateway.listRoles();
      if (mounted) {
        setState(() {
          _roles = roles;
          _selected =
              roles.where((role) => role.id == _selected?.id).firstOrNull ??
                  roles.firstOrNull;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _introduction.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickRole() async {
    final roles = _roles;
    if (roles == null || roles.isEmpty || _busy) return;
    final picked = await showModalBottomSheet<RoleOption>(
        context: context,
        showDragHandle: true,
        backgroundColor: ApricotScaffold.canvas,
        builder: (context) => SafeArea(
            child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('选择要分享的搭子', style: ApricotScaffold.h2Style)),
                  ApricotPanel(
                      child: Column(children: [
                    for (var i = 0; i < roles.length; i++)
                      ApricotRow(
                          title: roles[i].displayName,
                          subtitle: roles[i].typeLabel,
                          leading: AssistantAvatar(
                              role: roles[i].name, size: 46, cornerRadius: 23),
                          trailing: ApricotRadioIndicator(
                              selected: roles[i].id == _selected?.id,
                              checkmark: true),
                          showChevron: false,
                          showDivider: i < roles.length - 1,
                          onTap: () => Navigator.pop(context, roles[i])),
                  ])),
                ])));
    if (mounted && picked != null) {
      setState(() {
        _selected = picked;
        _newRequest();
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _selected == null || _busy) return;
    FocusScope.of(context).unfocus();
    final content = jsonEncode([
      _selected!.id,
      _title.text.trim(),
      _introduction.text.trim(),
      _tags.toList()..sort()
    ]);
    if (_submittedContent != null && _submittedContent != content) {
      _newRequest();
    }
    _submittedContent = content;
    setState(() => _busy = true);
    try {
      final gateway = widget.gateway;
      final share = gateway is CommunityPublishingGateway
          ? await (gateway as CommunityPublishingGateway)
              .publishCompanionDetail(
                  roleId: _selected!.id,
                  introduction: _introduction.text.trim(),
                  title: _title.text.trim(),
                  shareTags: _tags.toList()..sort(),
                  requestId: _requestId)
          : await gateway.publishCompanion(
              roleId: _selected!.id,
              introduction: _introduction.text.trim(),
              requestId: _requestId);
      if (mounted) Navigator.pop(context, share);
    } on ApiException catch (error) {
      if (mounted) showCenterToast(context, error.message);
    } catch (_) {
      if (mounted) showCenterToast(context, '分享未完成，请检查连接后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_busy,
      child: ApricotScaffold(
        appBar: AppBar(title: const Text('分享搭子'), centerTitle: true),
        body: _failed
            ? CommunityEmpty(
                title: '搭子暂时没加载出来',
                description: '重新连接后再试一次。',
                action: '重新加载',
                onAction: _load)
            : _roles == null
                ? const Center(child: CircularProgressIndicator())
                : Form(
                    key: _form,
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                        children: [
                          ApricotPanel(
                              featured: true,
                              padding: const EdgeInsets.all(14),
                              onTap: _pickRole,
                              child: Row(children: [
                                if (_selected != null) ...[
                                  AssistantAvatar(
                                      role: _selected!.name,
                                      size: 91,
                                      cornerRadius: 46),
                                  const SizedBox(width: 16),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(_selected!.displayName,
                                            style: ApricotScaffold.h1Style),
                                        const SizedBox(height: 4),
                                        const Text('已选择 · 更换搭子',
                                            style: ApricotScaffold.smallStyle),
                                      ])),
                                ] else ...[
                                  const ApricotCircleIcon(
                                      Icons.person_add_alt_1_outlined,
                                      size: 56,
                                      iconSize: 24),
                                  const SizedBox(width: 16),
                                  const Expanded(
                                      child: Text('选择要分享的搭子',
                                          style: ApricotScaffold.h2Style)),
                                ]
                              ])),
                          const SizedBox(height: 12),
                          ApricotFieldBox(
                              label: '分享标题',
                              child: TextFormField(
                                  controller: _title,
                                  enabled: !_busy,
                                  maxLength: 60,
                                  style: const TextStyle(
                                      fontSize: 15, color: ApricotScaffold.ink),
                                  decoration: const InputDecoration(
                                      hintText: '一起分享生活里的小确幸',
                                      counterText: '',
                                      filled: false,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none))),
                          const SizedBox(height: 12),
                          ApricotFieldBox(
                              label: '介绍与故事',
                              child: TextFormField(
                                  controller: _introduction,
                                  enabled: !_busy,
                                  minLines: 4,
                                  maxLines: 6,
                                  maxLength: 300,
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(
                                      fontSize: 15,
                                      height: 1.5,
                                      color: ApricotScaffold.ink),
                                  validator: (value) =>
                                      value == null || value.trim().isEmpty
                                          ? '写一句介绍，让大家认识 TA 吧'
                                          : null,
                                  decoration: const InputDecoration(
                                      hintText: 'TA 是什么样的搭子？适合一起聊些什么？',
                                      counterText: '',
                                      filled: false,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none))),
                          Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                  padding:
                                      const EdgeInsets.only(top: 6, right: 4),
                                  child: Text(
                                      '${_introduction.text.length} / 300',
                                      style: ApricotScaffold.smallStyle))),
                          ApricotSplitHeader('分享标签',
                              action: '${_tags.length} / 3'),
                          Wrap(spacing: 9, runSpacing: 9, children: [
                            for (final tag in [
                              '治愈陪伴',
                              '日常聊天',
                              '学习成长',
                              '生活分享',
                              '兴趣同好',
                              '温柔倾听'
                            ])
                              ApricotChip(
                                  label: tag,
                                  selected: _tags.contains(tag),
                                  onTap: _busy
                                      ? null
                                      : () => setState(() {
                                            if (_tags.contains(tag)) {
                                              _tags.remove(tag);
                                            } else if (_tags.length < 3) {
                                              _tags.add(tag);
                                            }
                                          })),
                          ]),
                          const SizedBox(height: 16),
                          const Text(
                              '其他人加入后会拥有独立副本，聊天记录与私人记忆不会分享，个人复刻音色会替换为系统音色。',
                              style: ApricotScaffold.paragraphStyle),
                        ])),
        bottomNavigationBar: ApricotFooter(
            child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: _busy || _roles == null ? null : _submit,
                    child: Text(_busy ? '正在分享…' : '发布分享')))),
      ));
}
