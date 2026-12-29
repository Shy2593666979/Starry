import 'package:starry/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:starry/core/role_avatar_assets.dart';

/// Shared soft square silhouette for people, companions and group covers.
class AvatarFrame extends StatelessWidget {
  const AvatarFrame(
      {required this.size,
      required this.child,
      this.color = StarryPalette.softSurface,
      this.cornerRadius,
      super.key});
  final double size;
  final Widget child;
  final Color color;
  final double? cornerRadius;
  static BorderRadius radius(double size) => BorderRadius.circular(size * .24);
  @override
  Widget build(BuildContext context) {
    // Clip the image and its transparent-pixel backdrop together. Painting
    // two antialiased edges independently leaves a light seam on dark photos.
    final content = ColoredBox(color: color, child: child);
    final radiusValue = cornerRadius ?? size * .24;
    return SizedBox.square(
        dimension: size,
        child: radiusValue >= size / 2
            ? ClipOval(
                clipBehavior: Clip.antiAliasWithSaveLayer, child: content)
            : radiusValue == 0
                ? ClipRect(child: content)
                : ClipRSuperellipse(
                    clipBehavior: Clip.antiAliasWithSaveLayer,
                    borderRadius: BorderRadius.circular(radiusValue),
                    child: content));
  }
}

const defaultAvatarAsset = 'assets/ink/launch.webp';

/// Resolve catalog IDs to the hand-drawn portraits bundled with the app.
String squareAvatarAsset(String asset) {
  final file = asset.split('/').last;
  if (file == 'starry_logo.png') return defaultAvatarAsset;
  if (!roleAvatarFiles.contains(file)) return asset;
  return 'assets/avatars_square/${file.replaceFirst('.png', '.webp')}';
}

class ChatPortrait extends StatelessWidget {
  const ChatPortrait(
      {required this.size,
      required this.child,
      this.onTap,
      this.onLongPress,
      super.key});
  final double size;
  final Widget child;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) {
    final portrait = SizedBox.square(dimension: size, child: child);
    if (onTap == null && onLongPress == null) return portrait;
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: portrait);
  }
}
