import 'package:starry/features/roles/presentation/guest_share_card.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/data/introduction_audio_player.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/roles/presentation/recent_conversation_preview.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:starry/features/roles/presentation/guest_share_sheet.dart';

class RoleDetailPage extends StatefulWidget {
  const RoleDetailPage({
    required this.role,
    required this.gateway,
    required this.onChat,
    this.onEdit,
    this.onShare,
    this.userAvatarData,
    this.userName = '',
    super.key,
  });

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
  bool _busy = false;
  bool _backgroundExpanded = false;
  late RoleOption _role;

  @override
  void initState() {
    super.initState();
    _role = widget.role;
  }

  Future<void> _preview([BuildContext? source]) async {
    if (_previewing) return;
    setState(() => _previewing = true);
    try {
      final data = await widget.gateway.previewRoleVoice(_role.id);
      if (mounted &&
          (source == null || source.mounted) &&
          ModalRoute.of(source ?? context)?.isCurrent == true) {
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

  Future<void> _chat() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onChat(_role);
      final roles = await widget.gateway.listRoles();
      if (mounted) {
        setState(
          () => _role =
              roles.where((role) => role.id == _role.id).firstOrNull ?? _role,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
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

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final role = _role;
    final storyText = role.background.isNotEmpty
        ? role.background
        : role.description.isNotEmpty
            ? role.description
            : '喜欢收集不同颜色的晚霞，也记得你喜欢喝热牛奶。';
    void openHome() {
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (page) => ApricotScaffold(
              appBar: AppBar(
                  title: Text('${role.displayName}的主页'), centerTitle: true),
              body: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  children: [
                    SizedBox(
                        height: 265,
                        child: Stack(children: [
                          Align(
                              alignment: Alignment.bottomRight,
                              child: TodayCompanionArt(
                                  roleName: role.name,
                                  width: 268,
                                  height: 260)),
                          Positioned(
                              top: 65,
                              left: 10,
                              right: 176,
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(role.displayName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.w600,
                                            color: c.textPrimary)),
                                    const SizedBox(height: 6),
                                    Text('你的星语搭子',
                                        style: TextStyle(
                                            fontSize: 17,
                                            color: c.textSecondary))
                                  ])),
                        ])),
                    TodayGlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('人物简介',
                                  style: TextStyle(
                                      fontSize: 19,
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              Text(storyText,
                                  style: TextStyle(
                                      fontSize: 18,
                                      height: 1.5,
                                      color: c.textSecondary)),
                              const SizedBox(height: 12),
                              Divider(height: 1, color: c.divider),
                              ApricotRow(
                                  leading: inkArt('people', 29),
                                  title: '关系',
                                  trailingText: role.typeLabel,
                                  showChevron: false),
                              ApricotRow(
                                  leading: inkArt('mini-microphone', 29),
                                  title: '音色',
                                  trailingText: role.voiceName ?? '人物声音',
                                  onTap: role.hasVoice
                                      ? () => _preview(page)
                                      : null),
                              ApricotRow(
                                  leading: inkArt('mini-bubble', 29),
                                  title: '说话风格',
                                  trailingText: role.speakingStyle,
                                  showChevron: false,
                                  showDivider: false),
                            ]))
                  ]),
              bottomNavigationBar: ApricotFooter(
                  child: SizedBox(
                      height: 52,
                      child: FilledButton(
                          onPressed: () {
                            Navigator.pop(page);
                            _chat();
                          },
                          child: const Text('开始聊天')))))));
    }

    return ApricotScaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: const Text('搭子详情',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
        centerTitle: true,
        actions: [
          if (widget.onShare != null || widget.gateway is HttpApiGateway)
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      final api = widget.gateway;
                      if (api is! HttpApiGateway) {
                        await widget.onShare?.call(_role);
                        return;
                      }
                      final action = await showGuestShareSheet(
                          context, widget.onShare != null);
                      if (action == null || !mounted) return;
                      if (action == GuestAction.community) {
                        await widget.onShare?.call(_role);
                        return;
                      }
                      setState(() => _busy = true);
                      try {
                        if (action == GuestAction.revoke) {
                          await api.revokeGuestLink(_role.id);
                          _notice('已停用之前的分享链接');
                        } else {
                          final link = await api.guestLink(_role.id);
                          if (!mounted) return;
                          if (action == GuestAction.send ||
                              action == GuestAction.save) {
                            final png = await guestCardPng(_role, link);
                            if (!context.mounted ||
                                ModalRoute.of(context)?.isCurrent != true) {
                              return;
                            }
                            final save = action == GuestAction.save;
                            final result =
                                await const MethodChannel('starry/device_tools')
                                    .invokeMethod<String>(
                                        save
                                            ? 'saveGuestImage'
                                            : 'shareGuestImage',
                                        png);
                            if (mounted && save && result != null) {
                              _notice(result == 'album'
                                  ? '名片已保存到相册 · 星语'
                                  : '名片已保存到手机');
                            }
                            return;
                          }
                          if (action != GuestAction.copy) return;
                          await Clipboard.setData(
                              ClipboardData(text: link.toString()));
                          _notice('链接已复制，发给好友即可聊天');
                        }
                      } catch (_) {
                        if (mounted) {
                          _notice(switch (action) {
                            GuestAction.send => '图片分享失败，请重试或选择复制聊天链接',
                            GuestAction.save => '名片保存失败，请稍后重试',
                            _ => '操作失败，请稍后重试',
                          });
                        }
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
              child: Text('分享', style: TextStyle(color: c.textPrimary)),
            )
          else if (widget.onEdit != null)
            TextButton(
              onPressed: _busy ? null : _edit,
              child: Text('编辑', style: TextStyle(color: c.textPrimary)),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
            child: Column(
              children: [
                Semantics(
                    label: '打开搭子主页',
                    button: true,
                    child: GestureDetector(
                        onTap: openHome,
                        child: AssistantAvatar(
                          role: role.name,
                          size: 174,
                          cornerRadius: 87,
                          closePortrait: true,
                          backgroundColor: c.avatarBg,
                        ))),
                const SizedBox(height: 3),
                Text(
                  role.displayName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '你的星语搭子',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: c.isDark ? c.textSecondary : const Color(0xFF263E5E),
                  ),
                ),
              ],
            ),
          ),
          TodayGlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                ApricotRow(
                  minHeight: 51,
                  leading: inkArt('people', 29),
                  title: '关系',
                  trailingText: role.typeLabel,
                  onTap: widget.onEdit == null ? null : _edit,
                ),
                ApricotRow(
                  minHeight: 51,
                  leading: inkArt('mini-microphone', 29),
                  title: _previewing ? '试听中…' : '音色',
                  trailingText:
                      role.voiceName ?? (role.hasVoice ? '人物声音' : '暂未设置声音'),
                  onTap: role.hasVoice && !_previewing ? _preview : null,
                ),
                ApricotRow(
                    minHeight: 51,
                    leading: inkArt('mini-bubble', 29),
                    title: '说话风格',
                    trailingText: role.speakingStyle,
                    showDivider: false,
                    onTap: openHome),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TodayGlassCard(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '关于${role.displayName}',
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  storyText,
                  maxLines: _backgroundExpanded ? null : 4,
                  overflow: _backgroundExpanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    height: 1.65,
                    color: c.isDark ? c.textPrimary : const Color(0xFF263E5E),
                  ),
                ),
                if (storyText.length > 90 ||
                    '\n'.allMatches(storyText).length > 3)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(
                        () => _backgroundExpanded = !_backgroundExpanded,
                      ),
                      child: Text(
                        _backgroundExpanded ? '收起' : '展开',
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ApricotSplitHeader(
            '最近对话',
            action: '查看全部 ›',
            onAction: _busy ? null : _chat,
          ),
          RecentConversationPreview(
            role: role,
            gateway: widget.gateway,
            userAvatarData: widget.userAvatarData,
            userName: widget.userName,
          ),
        ],
      ),
      bottomNavigationBar: ApricotFooter(
        bottom: 21,
        child: Row(
          children: [
            if (widget.onEdit != null) ...[
              Expanded(
                flex: 55,
                child: ApricotAltButton(
                  label: '编辑搭子',
                  height: 51,
                  onPressed: _busy ? null : _edit,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 100,
              child: SizedBox(
                height: 51,
                child: FilledButton(
                  onPressed: _busy ? null : _chat,
                  child: Text(_busy ? '正在进入…' : '开始聊天'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
