import 'dart:convert';
import 'package:starry/features/stickers/emoji_catalog.dart';

class ChatSticker {
  const ChatSticker(
      {required this.id,
      required this.label,
      required this.description,
      this.replacement});
  final String id, label, description;
  final ChatEmoji? replacement;
  static const prefix = '[[starry.sticker.v1]]';
  static const suffix = '[[/starry.sticker]]';
  String encode() => '$prefix${jsonEncode({
            'v': 1,
            'id': id,
            'label': label,
            'description': description
          })}$suffix';
  static ChatSticker? parse(String text) {
    if (!text.startsWith(prefix) ||
        !text.endsWith(suffix) ||
        text.length > 4000) {
      return null;
    }
    try {
      final data =
          jsonDecode(text.substring(prefix.length, text.length - suffix.length))
              as Map<String, dynamic>;
      if (data['v'] != 1 ||
          data['label'] is! String ||
          data['description'] is! String ||
          data['id'] is! String) {
        return null;
      }
      final label = data['label'] as String,
          description = data['description'] as String,
          id = data['id'] as String;
      if (label.trim().isEmpty ||
          label.runes.length > 30 ||
          description.trim().isEmpty ||
          description.runes.length > 300) {
        return null;
      }
      final replacement = legacyReplacements[id];
      if (replacement != null) {
        return ChatSticker(
            id: id,
            label: label,
            description: description,
            replacement: chatEmojis.firstWhere((e) => e.id == replacement));
      }
      if (!RegExp(r'^custom_[a-fA-F0-9-]{36}$').hasMatch(id)) {
        return null;
      }
      return ChatSticker(id: id, label: label, description: description);
    } catch (_) {
      return null;
    }
  }

  static String preview(String text) {
    final sticker = parse(text);
    return sticker == null ? text.replaceAll(RegExp(r'\[\[music:[\w-]+\]\]'), '[音乐]').replaceAll(RegExp(r'\[\[report:[\w-]+\]\]'), '[简报]').replaceAll(RegExp(r'\[\[place:[\w-]+\]\]'), '[地点]').replaceAll(RegExp(r'\[\[route:[\w-]+\]\]'), '[路线]') : '[表情] ${sticker.label}';
  }

  // Read-only compatibility for messages saved before the emoji panel.
  static const legacyReplacements = {
    'girlfriend_0': 'fingerheart', // 喜欢你
    'girlfriend_1': 'hug', // 抱抱
    'girlfriend_2': 'sleep', // 晚安啦
    'girlfriend_3': 'you-are-the-best', // 送你小花
    'boyfriend_0': 'hug', // 抱一下
    'boyfriend_1': 'muscle', // 一起加油
    'boyfriend_2': 'yawn', // 早点休息
    'boyfriend_3': 'headset', // 我在听
    'colleague_0': 'get', // 收到
    'colleague_1': 'drowsy', // 有点累了
    'colleague_2': 'partying', // 下班快乐
    'colleague_3': 'strive', // 开工！
    'teacher_0': 'thumbsup', // 真棒
    'teacher_1': 'comfort', // 慢慢来
    'teacher_2': 'ok-hand', // 懂啦
    'teacher_3': 'coffee', // 歇一歇
    'parent_0': 'eating-food', // 吃饭啦
    'parent_1': 'applause', // 做得好
    'parent_2': 'comfort', // 别着凉
    'parent_3': 'sleep', // 早点睡
    'child_0': 'yeah', // 耶！
    'child_1': 'wronged', // 有点委屈
    'child_2': 'highfive', // 击个掌
    'child_3': 'inspiration', // 看我画的
  };
}

abstract interface class StickerGateway {
  String stickerImageUrl(String id);
  String? get stickerToken;
}
