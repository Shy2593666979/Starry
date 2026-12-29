import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:starry/core/theme/home_palette.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar(
      {this.avatarData,
      this.username = '',
      required this.size,
      this.backgroundColor,
      this.foregroundColor,
      this.backgroundGradient,
      this.initialTextStyle,
      this.useAppFallback = false,
      super.key});

  final String? avatarData;
  final bool useAppFallback;
  final String username;
  final double size;
  final Color? backgroundColor, foregroundColor;
  final Gradient? backgroundGradient;
  final TextStyle? initialTextStyle;

  static const initialBackground = HomePalette.accentSoft;
  static const initialForeground = HomePalette.heroSubInk;
  static const emptyBackground = HomePalette.pillIdle;

  /// The same warm cream and brown identity palette follows the user everywhere.
  static ({Color background, Color foreground}) toneFor(String username) =>
      (background: initialBackground, foreground: initialForeground);

  static String initialFor(String username) {
    final name = username.trim();
    return name.isEmpty ? '' : name.characters.last;
  }

  static bool _looksLikeImage(Uint8List bytes) =>
      (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50) || // PNG
      (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8) || // JPEG
      (bytes.length >= 4 && bytes[0] == 0x47 && bytes[1] == 0x49) || // GIF
      (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[8] == 0x57); // WEBP

  Widget _defaultAvatar() => Image.asset(defaultAvatarAsset,
      fit: BoxFit.contain, semanticLabel: '未设置头像');

  Widget _frame(Widget child) => AvatarFrame(
      size: size, color: backgroundColor ?? initialBackground, child: child);

  @override
  Widget build(BuildContext context) {
    final data = avatarData;
    if (data != null && data.isNotEmpty) {
      try {
        final bytes = base64Decode(data);
        if (_looksLikeImage(bytes)) {
          return _frame(Image.memory(bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _defaultAvatar()));
        }
      } on FormatException {
        // Invalid or missing uploads use the brand star.
      }
    }
    return _frame(_defaultAvatar());
  }
}
