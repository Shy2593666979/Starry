import 'package:flutter/material.dart';
import 'package:starry/features/stickers/emoji_catalog.dart';
export 'package:starry/features/stickers/emoji_catalog.dart';

// One editor code unit per WidgetSpan keeps cursor and mention offsets aligned.
// Only readable tags are sent or saved, independent of panel order.
class EmojiText {
  static const _start = 0xe000;
  static String insert(ChatEmoji e) =>
      String.fromCharCode(_start + chatEmojis.indexOf(e));
  static final _draft =
      RegExp('[${insert(chatEmojis.first)}-${insert(chatEmojis.last)}]');
  static final _tags = RegExp(r'\[表情：([^\]\n]{1,30})\]');
  static final _byTag = {for (final e in chatEmojis) e.token: e};
  static final recent = ValueNotifier<List<ChatEmoji>>([]);
  static ChatEmoji _decode(Match m) => chatEmojis[m[0]!.codeUnitAt(0) - _start];
  static String encode(String draft) =>
      draft.replaceAllMapped(_draft, (m) => _decode(m).token);
  static void remember(String text) {
    final next = [...recent.value];
    for (final m in _tags.allMatches(text)) {
      final e = _byTag[m[0]];
      if (e != null) {
        next.remove(e);
        next.insert(0, e);
      }
    }
    recent.value = next.take(30).toList();
  }

  static TextSpan span(String text, {bool editing = false, TextStyle? style}) {
    final parts = <InlineSpan>[];
    var cursor = 0;
    for (final m in (editing ? _draft : _tags).allMatches(text)) {
      final e = editing ? _decode(m) : _byTag[m[0]];
      if (e == null) continue;
      if (m.start > cursor) {
        parts.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      parts.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle, child: art(e, 22)));
      cursor = m.end;
    }
    if (cursor == 0) return TextSpan(text: text, style: style);
    if (cursor < text.length) parts.add(TextSpan(text: text.substring(cursor)));
    return TextSpan(style: style, children: parts);
  }

  static Widget art(ChatEmoji e, double size) => Image.asset(e.asset,
      width: size, height: size, semanticLabel: e.label, fit: BoxFit.contain);
  static Widget? bare(String text) {
    if (!text.startsWith('[表情：')) return null;
    final items = <ChatEmoji>[];
    var cursor = 0;
    for (final m in _tags.allMatches(text)) {
      final e = _byTag[m[0]];
      if (e == null || m.start != cursor || items.length >= 3) return null;
      items.add(e);
      cursor = m.end;
    }
    if (cursor != text.length) return null;
    return Wrap(
        spacing: 4,
        children: [for (final e in items) art(e, items.length == 1 ? 40 : 34)]);
  }

  static Widget message(String text, {required TextStyle style}) =>
      text.contains('[表情：')
          ? Text.rich(span(text),
              style: style, textWidthBasis: TextWidthBasis.longestLine)
          : Text(text, style: style, textWidthBasis: TextWidthBasis.longestLine);
}

class EmojiEditingController extends TextEditingController {
  @override
  TextSpan buildTextSpan(
      {required BuildContext context,
      TextStyle? style,
      required bool withComposing}) {
    if (!EmojiText._draft.hasMatch(text)) {
      return super.buildTextSpan(
          context: context, style: style, withComposing: withComposing);
    }
    final range = value.composing;
    if (!withComposing || !value.isComposingRangeValid || range.isCollapsed) {
      return EmojiText.span(text, editing: true, style: style);
    }
    return TextSpan(style: style, children: [
      EmojiText.span(range.textBefore(text), editing: true),
      EmojiText.span(range.textInside(text),
          editing: true,
          style: const TextStyle(decoration: TextDecoration.underline)),
      EmojiText.span(range.textAfter(text), editing: true)
    ]);
  }
}
