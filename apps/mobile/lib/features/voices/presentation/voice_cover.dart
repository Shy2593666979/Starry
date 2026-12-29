import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// An asset cover represents a voice, never the portrait of a linked companion.
class VoiceCover extends StatelessWidget {
  const VoiceCover(
      {required this.id,
      this.size = 56,
      this.playing = false,
      this.showPlay = false,
      super.key});
  final String id;
  final double size;
  final bool playing, showPlay;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final index = id.codeUnits.fold<int>(0, (a, b) => a * 31 + b) & 3;
    const tones = [
      Color(0xffe3edff),
      Color(0xffffefd8),
      Color(0xffede9ff),
      Color(0xffffe7ed)
    ];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.isDark ? c.soft : tones[index],
        image: c.isDark ? null : inkPaperTexture,
        borderRadius: BorderRadius.circular(showPlay ? size / 2 : size * .26),
      ),
      alignment: Alignment.center,
      child: showPlay
          ? Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: c.textPrimary, size: size * .62)
          : inkArt(
              index.isEven ? 'mini-headphones' : 'mini-microphone', size * .8),
    );
  }
}
