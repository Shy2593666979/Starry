import 'package:bingo/core/theme/app_theme.dart';
import 'package:bingo/core/theme/home_palette.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/community/data/community_gateway.dart';
import 'package:bingo/features/group_chat/data/group_gateway.dart';
import 'package:bingo/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';

import 'package:bingo/features/settings/presentation/profile_menu_icon.dart';

class ReferenceMyPage extends StatefulWidget {
  const ReferenceMyPage(
      {required this.profile,
      required this.roles,
      required this.groups,
      required this.community,
      required this.onEdit,
      required this.onSettings,
      required this.onShares,
      required this.onFavorites,
      required this.onRole,
      required this.onGroup,
      required this.onShare,
      required this.onCreate,
      required this.onPartners,
      this.onMessages,
      this.onGroups,
      this.onAppearance,
      this.onVoices,
      this.onManageRoles,
      super.key});
  final UserProfile profile;
  final RoleGateway roles;
  final GroupGateway groups;
  final CommunityGateway community;
  final Future<void> Function() onEdit, onSettings, onCreate;
  final Future<void> Function()? onAppearance;
  final VoidCallback onShares, onFavorites, onPartners;
  final VoidCallback? onMessages;
  final VoidCallback? onGroups;
  final VoidCallback? onVoices, onManageRoles;
  final Future<void> Function(String) onRole, onShare;
  final Future<void> Function(ChatGroup) onGroup;
  @override
  State<ReferenceMyPage> createState() => ReferenceMyPageState();
}

class ReferenceMyPageState extends State<ReferenceMyPage> {
  List<ChatGroup> _groups = [];
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final groups = await widget.groups.listGroups();
      if (mounted) {
        setState(() {
          _groups = groups;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Widget _menu(ProfileMenuSymbol symbol, String title, VoidCallback onTap,
          {bool divider = true}) =>
      Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: HomePalette.accentSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: ProfileMenuIcon(
                          symbol,
                          size: 20,
                          color: HomePalette.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(title,
                            style: BingoTypography.menuTitle.copyWith(
                                fontSize: 16,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: HomePalette.ink)),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        size: 20, color: Color(0xFF9E9086)),
                  ]),
                ),
              ),
              if (divider)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: HomePalette.divider,
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _cardGroup(List<Widget> rows) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: HomePalette.recentSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: HomePalette.entryBorder.withValues(alpha: .7),
          ),
          boxShadow: HomePalette.cardShadow,
        ),
        child: Column(children: rows),
      );

  Widget _profile() {
    final username = widget.profile.username?.trim();
    return InkWell(
      onTap: widget.onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 20, 24),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.7),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14865436),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: UserAvatar(
                avatarData: widget.profile.userAvatarData,
                username: username?.isNotEmpty == true ? username! : '',
                size: 74,
                initialTextStyle:
                    const TextStyle(fontSize: 34, fontWeight: FontWeight.w400),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                      username?.isNotEmpty == true ? username! : 'Bingo 用户',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BingoTypography.profileName.copyWith(
                          fontSize: 23,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: HomePalette.ink)),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 8.5,
                  height: 8.5,
                  decoration: const BoxDecoration(
                    color: HomePalette.onlineGreen,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded,
              size: 22, color: Color(0xFF6E5F55)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MainApricotBackdrop(
      child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
              color: HomePalette.accent,
              backgroundColor: HomePalette.recentSurface,
              onRefresh: refresh,
              child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    _profile(),
                    if (_failed)
                      TextButton(
                          onPressed: refresh,
                          child: const Text('部分信息加载失败，点击重试')),
                    _cardGroup([
                      _menu(ProfileMenuSymbol.me, '我的搭子',
                          widget.onManageRoles ?? widget.onPartners),
                      _menu(ProfileMenuSymbol.group, '我的群聊',
                          widget.onGroups ?? () => _showGroups(context)),
                      if (widget.onVoices != null)
                        _menu(ProfileMenuSymbol.waveform, '我的音色',
                            widget.onVoices!),
                      _menu(ProfileMenuSymbol.share, '我的分享', widget.onShares),
                      _menu(ProfileMenuSymbol.star, '我的收藏', widget.onFavorites,
                          divider: false),
                    ]),
                    const SizedBox(height: 14),
                    _cardGroup([
                      _menu(ProfileMenuSymbol.shirt, '外观设置',
                          widget.onAppearance ?? widget.onSettings),
                      _menu(ProfileMenuSymbol.settings, '设置',
                          widget.onSettings,
                          divider: false),
                    ]),
                  ]))));

  void _showGroups(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            const ListTile(
                title: Text('我的群聊',
                    style: TextStyle(fontWeight: FontWeight.w500))),
            if (_groups.isEmpty) const ListTile(title: Text('还没有群聊，可在创建中心创建')),
            for (final group in _groups)
              ListTile(
                  title: Text(group.name),
                  subtitle: Text('${group.activeMembers.length}位搭子'),
                  onTap: () {
                    Navigator.pop(sheet);
                    widget.onGroup(group);
                  })
          ])));
}
