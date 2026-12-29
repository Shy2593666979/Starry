import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/community/data/community_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';

class ReferenceMyPage extends StatefulWidget {
  const ReferenceMyPage({
    required this.profile,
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
    super.key,
  });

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

  Widget _gridItem(TodaySymbol symbol, String label, VoidCallback onTap) {
    final c = TodayColors.of(context);
    return IconFeedback(
               size: const Size.square(63), radius: 20, top: 3,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: inkArt(symbol.name, 63)),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w500,
                color: c.mainInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu(TodaySymbol symbol, String title, VoidCallback onTap,
      {bool divider = true}) {
    final c = TodayColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          decoration: divider
              ? BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: c.divider, width: 1)),
                )
              : null,
          child: Row(
            children: [
              inkArt(symbol.name, 35),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: c.mainInk,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TodayIcon(TodaySymbol.chevronRight, size: 19, color: c.mainInk),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileBanner() {
    final c = TodayColors.of(context);
    final username = widget.profile.username?.trim();

    return InkWell(
      onTap: widget.onEdit,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 20, 10, 30),
        child: Row(
          children: [
            ClipOval(
                child: UserAvatar(
                    avatarData: widget.profile.userAvatarData,
                    username: username ?? '',
                    size: 102,
                    useAppFallback: true)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          username?.isNotEmpty == true ? username! : '星语用户',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: c.mainInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      TodayIcon(
                        TodaySymbol.chevronRight,
                        size: 20,
                        color: c.mainInk,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '喜欢聊天与探索',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.w400,
                      color: c.isDark ? c.subInk : const Color(0xFF475E7B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final shortcuts = <(TodaySymbol, String, VoidCallback)>[
      (
        TodaySymbol.doc,
        '我的内容',
        widget.onMessages ?? widget.onPartners,
      ),
      (
        TodaySymbol.people,
        '我的搭子',
        widget.onManageRoles ?? widget.onPartners,
      ),
      (
        TodaySymbol.groups,
        '我的群聊',
        widget.onGroups ?? () => _showGroups(context),
      ),
      if (widget.onVoices != null) (TodaySymbol.mic, '我的音色', widget.onVoices!),
      (TodaySymbol.share, '我的分享', widget.onShares),
      (TodaySymbol.star, '我的收藏', widget.onFavorites),
    ];

    return Theme(
        data: Theme.of(context).copyWith(extensions: [
          ...Theme.of(context)
              .extensions
              .values
              .where((e) => e is! TodayColors),
          c.isDark
              ? c
              : c.copyWith(
                  cardPrimary: const Color(0x82FFFFFF),
                  cardBorder: const Color(0xDDFFFFFF))
        ]),
        child: PaperBackdrop.tab(
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: c.primaryBg,
              backgroundColor: c.solidSurface,
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(10, 29, 10, 145),
                children: [
                  _profileBanner(),
                  if (_failed)
                    TextButton(
                      onPressed: refresh,
                      child: const Text('部分信息加载失败，点击重试'),
                    ),
                  const SizedBox(height: 6),
                  TodayGlassCard(
                    radius: 22,
                    padding: const EdgeInsets.fromLTRB(8, 13, 8, 11),
                    margin: const EdgeInsets.only(bottom: 20),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const columns = 3;
                        final rows = (shortcuts.length / columns).ceil();
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var r = 0; r < rows; r++) ...[
                              if (r > 0) const SizedBox(height: 9),
                              Row(
                                children: [
                                  for (var col = 0; col < columns; col++)
                                    Expanded(
                                      child: (r * columns + col) <
                                              shortcuts.length
                                          ? _gridItem(
                                              shortcuts[r * columns + col].$1,
                                              shortcuts[r * columns + col].$2,
                                              shortcuts[r * columns + col].$3,
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  TodayGlassCard(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _menu(
                          TodaySymbol.palette,
                          '外观设置',
                          widget.onAppearance ?? widget.onSettings,
                        ),
                        _menu(
                          TodaySymbol.settings,
                          '设置',
                          widget.onSettings,
                          divider: false,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
  }

  void _showGroups(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text(
                  '我的群聊',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              if (_groups.isEmpty)
                const ListTile(title: Text('还没有群聊，可在创建中心创建')),
              for (final group in _groups)
                ListTile(
                  title: Text(group.name),
                  subtitle: Text('${group.activeMembers.length}位搭子'),
                  onTap: () {
                    Navigator.pop(sheet);
                    widget.onGroup(group);
                  },
                ),
            ],
          ),
        ),
      );
}
