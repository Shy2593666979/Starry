import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';
import 'package:starry/core/role_avatar_store.dart';

// Older conversations can have a role key without a catalog asset.
String assistantAvatarAsset(String? role) => switch (role) {
      '男朋友' => 'assets/images/boyfriend.png',
      '女朋友' => 'assets/images/girlfriend.png',
      '家长' || '邻家大叔' => 'assets/images/parent.png',
      '老师' || '导师' => 'assets/images/teacher.png',
      '弟弟' || '小朋友' || '小孩' || '儿子' || '女儿' => 'assets/images/child.png',
      '同事' || '朋友' => 'assets/images/colleague.png',
      '闺蜜' => 'assets/images/bestie.png',
      '好兄弟' => 'assets/images/bro.png',
      '学姐' => 'assets/images/senior_sister.png',
      '学长' => 'assets/images/senior_brother.png',
      '知己' || '树洞搭子' => 'assets/images/confidant.png',
      '运动搭子' => 'assets/images/fitness.png',
      '董事长' || '雷军' => 'assets/images/chairman.png',
      '公司高管' || '余承东' => 'assets/images/executive.png',
      '网红人物' || '范小勤' => 'assets/images/xiaofan.png',
      'IG Wei' => 'assets/images/ig_wei.png',
      'IG Meiko' => 'assets/images/ig_meiko.png',
      'IG TheShy' => 'assets/images/ig_shy.png',
      'IG Rookie' => 'assets/images/ig_rookie.png',
      'IG JiaQi' => 'assets/images/ig_jiaqi.png',
      _ => defaultAvatarAsset,
    };

class AssistantAvatar extends StatelessWidget {
  /// Uses the exact decode dimensions of the visible avatar, sharing its cache.
  static ImageProvider imageProviderFor(String? role) {
    final bytes = RoleAvatarStore.images.value[role];
    if (bytes != null) return MemoryImage(bytes);
    return ResizeImage(
        AssetImage(squareAvatarAsset(
            RoleAvatarStore.assets[role] ?? assistantAvatarAsset(role))),
        width: 512,
        height: 512);
  }

  static Future<void> precacheAvatars(
          BuildContext context, Iterable<String?> roles) =>
      Future.wait(roles.toSet().map((role) => precacheImage(
              imageProviderFor(role), context, onError: (_, __) {})))
          .timeout(const Duration(seconds: 3), onTimeout: () => []);

  const AssistantAvatar({
    required this.role,
    required this.size,
    this.showOnline = false,
    this.cornerRadius,
    this.closePortrait = false,
    this.onlineDotSize,
    this.onlineBorderWidth = 1.5,
    this.backgroundColor,
    super.key,
  });

  final String? role;
  final double size;
  final bool showOnline;
  final double? cornerRadius;
  final bool closePortrait;
  final double? onlineDotSize;
  final double onlineBorderWidth;
  final Color? backgroundColor;

  Widget _asset() => Image.asset(
      squareAvatarAsset(
          RoleAvatarStore.assets[role] ?? assistantAvatarAsset(role)),
      fit: BoxFit.cover,
      cacheWidth: 512,
      cacheHeight: 512,
      errorBuilder: (_, __, ___) =>
          Image.asset(defaultAvatarAsset, fit: BoxFit.cover));

  @override
  Widget build(BuildContext context) {
    final dotSize = onlineDotSize ?? size * 0.17;
    return SizedBox.square(
      dimension: size + (showOnline ? dotSize * 0.18 : 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ListenableBuilder(
              listenable: Listenable.merge(
                  [RoleAvatarStore.images, RoleAvatarStore.backgrounds]),
              builder: (context, _) {
                final uploaded = RoleAvatarStore.images.value[role];
                final portrait = Transform.scale(
                    scale: closePortrait && uploaded != null ? 1.22 : 1,
                    alignment: const Alignment(0, -0.45),
                    child: uploaded != null
                        ? Image.memory(uploaded,
                            gaplessPlayback: true,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _asset())
                        : _asset());
                return AvatarFrame(
                    size: size,
                    cornerRadius: cornerRadius,
                    color: backgroundColor ??
                        Color(RoleAvatarStore.backgroundFor(role)),
                    child: portrait);
              }),
          if (showOnline)
            Positioned(
              right: 0,
              bottom: 1,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: StarryPalette.online,
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: Colors.white, width: onlineBorderWidth),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
