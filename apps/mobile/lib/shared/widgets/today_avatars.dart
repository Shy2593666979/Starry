import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';

/// Circular companion avatar matching `.av { border-radius: 50%; background: #fff8ef }`.
class TodayCircleAvatar extends StatelessWidget {
  const TodayCircleAvatar({
    required this.role,
    this.size = 48,
    super.key,
  });

  final String? role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return AssistantAvatar(
      role: role,
      size: size,
      cornerRadius: size / 2,
      backgroundColor: c.avatarBg,
    );
  }
}

/// 2x2 circular mini-avatar grid (`23x23` with `2px` gap = `48x48`) matching `home.png` & `chats.png`.
class TodayGroupAvatar extends StatelessWidget {
  const TodayGroupAvatar({
    required this.members,
    this.size = 48,
    super.key,
  });

  final List<GroupPerson> members;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final roles =
        members.where((m) => m.active).map((m) => m.roleName).toList();
    if (roles.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.buttonBg,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: TodayIcon(TodaySymbol.chat,
            size: size * 0.45, color: c.textSecondary),
      );
    }
    if (roles.length == 1) {
      return TodayCircleAvatar(role: roles.first, size: size);
    }
    const gap = 2.0;
    final tile = (size - gap) / 2;
    final shown = roles.take(4).toList();
    return SizedBox.square(
      dimension: size,
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final role in shown) TodayCircleAvatar(role: role, size: tile),
        ],
      ),
    );
  }
}

/// Full-cutout companion portrait for Hero card (`home.png`) and Community grid (`community.png`).
class TodayCompanionArt extends StatelessWidget {
  const TodayCompanionArt({
    required this.roleName,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    super.key,
  });

  final String roleName;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>>(
      valueListenable: RoleAvatarStore.images,
      builder: (_, bytesMap, __) {
        final bytes = RoleAvatarStore.images.value[roleName];
        if (bytes != null) {
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          );
        }
        final asset = squareAvatarAsset(
          RoleAvatarStore.assets[roleName] ?? assistantAvatarAsset(roleName),
        );
        return Image.asset(
          asset,
          width: width,
          height: height,
          fit: fit,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        );
      },
    );
  }
}

/// Horizontal companion strip matching the Xingyu design (我的搭子).
class TodayCompanionStrip extends StatelessWidget {
  const TodayCompanionStrip({
    required this.items,
    required this.onTap,
    this.selectedIndex,
    super.key,
  });

  final List<({String id, String roleName, String displayName})> items;
  final ValueChanged<int> onTap;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final shown = items.take(5).toList();
    return TodayGlassCard(
      radius: 19,
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
      child: Row(
        children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: i < shown.length
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTap(i),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkPortrait(
                            role: shown[i].roleName,
                            size: 54.5,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            shown[i].displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                              color: c.mainInk,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

/// The same portraits as detail pages, with uploaded images taking priority.
class InkPortrait extends StatelessWidget {
  const InkPortrait(
      {required this.role,
      required this.size,
      this.hero = false,
      this.fallback,
      super.key});
  final String role;
  final double size;
  final bool hero;
  final Widget? fallback;

  static String? asset(String name) =>
      fromAsset(RoleAvatarStore.assets[name] ?? assistantAvatarAsset(name));
  static String? fromAsset(String path) {
    final asset = squareAvatarAsset(path);
    return asset == defaultAvatarAsset ||
            asset.startsWith('assets/avatars_square/')
        ? asset
        : null;
  }

  static Future<void> preload(BuildContext context, Iterable<String> roles) =>
      Future.wait(roles.toSet().map((name) {
        final ink = asset(name);
        return precacheImage(
            ink != null && !RoleAvatarStore.images.value.containsKey(name)
                ? AssetImage(ink)
                : AssistantAvatar.imageProviderFor(name),
            context,
            onError: (_, __) {});
      })).timeout(const Duration(seconds: 3), onTimeout: () => []);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: RoleAvatarStore.images,
      builder: (context, images, _) {
        final path = asset(role);
        if (path == null || images.containsKey(role)) {
          return fallback ?? TodayCircleAvatar(role: role, size: size);
        }
        final art = Image.asset(path,
            width: size,
            height: size,
            alignment: Alignment.bottomCenter,
            fit: hero ? BoxFit.cover : BoxFit.contain,
            excludeFromSemantics: true);
        return hero
            ? Center(
                child: FractionallySizedBox(
                    widthFactor: .82,
                    child: AspectRatio(
                        aspectRatio: 1, child: ClipOval(child: art))))
            : ClipOval(child: art);
      });
}
