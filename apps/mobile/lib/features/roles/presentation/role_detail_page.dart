import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/features/auth/presentation/role_edit_summary.dart';
import 'package:bingo/features/auth/data/introduction_audio_player.dart';
import 'package:bingo/features/roles/presentation/recent_conversation_preview.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';

class RoleDetailPage extends StatefulWidget {
  const RoleDetailPage(
      {required this.role,
      required this.gateway,
      required this.onChat,
      this.onEdit,
      this.onShare,
      this.userAvatarData,
      this.userName = '',
      super.key});
  final RoleOption role;
  final RoleGateway gateway;
  final Future<void> Function(RoleOption) onChat;
  final Future<void> Function()? onEdit;
  final Future<void> Function(RoleOption)? onShare;
  final String? userAvatarData;
  final String userName;
  @override
  State<RoleDetailPage> createState() => _RoleDetailPageState();
}

class _RoleDetailPageState extends State<RoleDetailPage> {
  final _audio = IntroductionAudioPlayer();
  bool _previewing = false;
  Future<void> _preview() async {
    if (_previewing) return;
    setState(() => _previewing = true);
    try {
      final data = await widget.gateway.previewRoleVoice(_role.id);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        await _audio.play(data);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('试听失败，请稍后再试')));
      }
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  @override
  void dispose() {
    _audio.stop();
    super.dispose();
  }

  bool _busy = false;
  bool _backgroundExpanded = false;
  late RoleOption _role;
  @override
  void initState() {
    super.initState();
    _role = widget.role;
  }

  Future<void> _chat() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onChat(_role);
      final roles = await widget.gateway.listRoles();
      if (mounted) {
        setState(() => _role =
            roles.where((role) => role.id == _role.id).firstOrNull ?? _role);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tags(List<String> tags) => Wrap(spacing: 9, runSpacing: 9, children: [
        for (final tag in tags) ApricotChip(label: tag, selected: true)
      ]);

  @override
  Widget build(BuildContext context) {
    final role = _role;
    final storyText = role.background.isNotEmpty
        ? role.background
        : role.description.isNotEmpty
            ? role.description
            : '喜欢听你说生活里的小事，愿意陪你慢慢把烦恼理清楚。';
    return ApricotScaffold(
      appBar: AppBar(title: const Text('搭子详情'), centerTitle: true, actions: [
        if (widget.onShare != null)
          TextButton(
              onPressed: _busy ? null : () => widget.onShare!(_role),
              child: const Text('分享')),
      ]),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            ApricotPanel(
                featured: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 21),
                child: Column(children: [
                  AssistantAvatar(
                      role: role.name,
                      size: 91,
                      cornerRadius: 46,
                      closePortrait: true),
                  const SizedBox(height: 9),
                  Text(role.displayName,
                      textAlign: TextAlign.center,
                      style: ApricotScaffold.h1Style),
                  const SizedBox(height: 4),
                  Text(
                      [
                        role.typeLabel.isEmpty ? '陪伴搭子' : role.typeLabel,
                        role.builtin
                            ? 'Bingo 官方搭子'
                            : role.sourcePublicationId != null
                                ? '来自社区的搭子'
                                : '我创建的搭子'
                      ].join(' · '),
                      style: ApricotScaffold.smallStyle)
                ])),
            const SizedBox(height: 12),
            ApricotPanel(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(storyText,
                          maxLines: _backgroundExpanded ? null : 4,
                          overflow: _backgroundExpanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15,
                              height: 1.8,
                              color: ApricotScaffold.ink)),
                      if (storyText.length > 90 ||
                          '\n'.allMatches(storyText).length > 3)
                        Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                                onPressed: () => setState(() =>
                                    _backgroundExpanded = !_backgroundExpanded),
                                child: Text(_backgroundExpanded ? '收起' : '展开',
                                    style: const TextStyle(fontSize: 13)))),
                      const SizedBox(height: 14),
                      VoiceSummary(
                          label: role.voiceName ??
                              (role.hasVoice ? '人物声音' : '暂未设置声音'),
                          playing: _previewing,
                          preview:
                              role.hasVoice && !_previewing ? _preview : null,
                          select: null)
                    ])),
            if (role.personalityTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              _tags(role.personalityTags),
            ],
            ApricotSplitHeader('最近对话',
                action: '查看全部 ›', onAction: _busy ? null : _chat),
            RecentConversationPreview(
                role: role,
                gateway: widget.gateway,
                userAvatarData: widget.userAvatarData,
                userName: widget.userName),
          ]),
      bottomNavigationBar: ApricotFooter(
          child: Row(children: [
        if (widget.onEdit != null) ...[
          Expanded(
              flex: 55,
              child: ApricotAltButton(
                  label: '编辑搭子', onPressed: _busy ? null : _edit)),
          const SizedBox(width: 10)
        ],
        Expanded(
            flex: 100,
            child: FilledButton(
                onPressed: _busy ? null : _chat,
                child: Text(_busy ? '正在进入…' : '进入聊天',
                    style: ApricotScaffold.buttonTextStyle)))
      ])),
    );
  }

  Future<void> _edit() async {
    await widget.onEdit?.call();
    if (!mounted) return;
    final roles = await widget.gateway.listRoles();
    if (!mounted) return;
    final updated = roles.where((role) => role.id == _role.id).firstOrNull;
    if (updated == null) {
      Navigator.pop(context);
      return;
    }
    setState(() => _role = updated);
  }
}
