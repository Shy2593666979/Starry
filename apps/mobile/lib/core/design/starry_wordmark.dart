import 'package:flutter/material.dart';

/// Five-point mascot for the startup screen.
/// Retains the public widget name so existing callers share the same branding.
class StarryWordmark extends StatelessWidget {
  const StarryWordmark({required this.width, required this.height, super.key});

  final double width, height;
  @override
  Widget build(BuildContext context) => Semantics(
      label: '星语',
      image: true,
      child: Image.asset(
        'assets/ink/launch.webp',
        width: width,
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ));
}
