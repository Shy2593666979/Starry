import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Quiet, bordered surfaces used by profile and creation screens.
class StarrySurface extends StatelessWidget {
  const StarrySurface(
      {required this.child,
      this.padding = const EdgeInsets.all(16),
      this.onTap,
      this.radius = 21,
      super.key});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: ApricotScaffold.paper,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: ApricotScaffold.cardShadow,
        ),
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
              side: BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class StarrySectionTitle extends StatelessWidget {
  const StarrySectionTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, color: StarryPalette.ink));
}
