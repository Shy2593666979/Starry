import 'package:starry/features/stickers/chat_emoji.dart';
import 'dart:convert';
import 'package:starry/features/stickers/sticker.dart';
import 'package:starry/features/stickers/sticker_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('old messages render with the current emoji assets',
      (tester) async {
    expect(ChatSticker.legacyReplacements.length, 24);
    for (final entry in ChatSticker.legacyReplacements.entries) {
      final sticker =
          ChatSticker(id: entry.key, label: '历史表情', description: '原文');
      final restored = ChatSticker.parse(sticker.encode())!;
      expect(restored.replacement!.id, entry.value);
      expect(ChatSticker.preview(sticker.encode()), '[表情] 历史表情');
    }
    const hug = ChatSticker(id: 'girlfriend_1', label: '抱抱', description: '拥抱');
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: StickerMessageView(ChatSticker.parse(hug.encode())!))));
    await tester.pumpAndSettle();
    expect(
        (tester.widget<Image>(find.byType(Image)).image as AssetImage)
            .assetName,
        'assets/chat_emoji/hug.webp');
    expect(tester.getSize(find.byType(Image)), const Size.square(40));
    expect(ChatSticker.parse('普通消息'), isNull);
    expect(ChatSticker.parse('${ChatSticker.prefix}bad${ChatSticker.suffix}'),
        isNull);
  });

  test('custom sticker captions persist without losing original Unicode', () {
    const sticker = ChatSticker(
        id: 'custom_12345678-1234-1234-1234-123456789abc',
        label: '晚安啦🌙',
        description: '晚安啦🌙');
    final stored = jsonDecode(jsonEncode({'content': sticker.encode()}));
    expect(ChatSticker.parse(stored['content'])!.label, '晚安啦🌙');
  });

  test('emoji tags round trip, and expressive faces stay together', () {
    expect(chatEmojis.length, 215);
    expect(chatEmojis.map((e) => e.token).toSet().length, 215);
    for (final e in chatEmojis) {
      expect(EmojiText.encode(EmojiText.insert(e)), e.token);
    }
    expect(
        chatEmojis.where((e) => e.category == '小黄豆').map((e) => e.id),
        containsAll([
          'praise',
          'yeah',
          'me-me-me',
          'wave',
          'salute-face',
          'one-second',
          'clap',
          'go-go-go',
          'strive',
          'hug',
          'comfort',
          'love',
          'full-moon-face',
          'new-moon-face',
          'partying',
          'get',
          'done',
          'thanks-banner',
          'thanks-face',
          'lgtm',
          'on-it',
          'glance',
          'betrayed',
          'headset',
          'typing'
        ]));
    expect(chatEmojis.where((e) => e.category == '袋鼠'), hasLength(6));
    expect(EmojiText.bare('[表情：微笑]好'), isNull);
    expect(EmojiText.bare('[表情：微笑]' * 4), isNull);
    expect(EmojiText.span('好[表情：微笑]').children!.last, isA<WidgetSpan>());
  });
  test('all emoji groups are contiguous with common reactions first', () {
    final groups = <String>[];
    for (final e in chatEmojis) {
      if (groups.isEmpty || groups.last != e.category) groups.add(e.category);
    }
    expect(groups, ['小黄豆', '互动', '奶龙', '奶蛙', '袋鼠', '趣味']);
    expect(
        chatEmojis.where((e) => e.category == '互动').take(6).map((e) => e.label),
        ['赞', '踩', 'OK手势', 'OK', '牛', '鼓掌']);
    expect(chatEmojis.map((e) => e.id).toSet(), hasLength(215));
  });

  testWidgets('standard sizes and six columns on narrow screens',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ChatEmoji? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      EmojiText.bare('[表情：微笑]')!,
      EmojiText.bare('[表情：微笑]' * 2)!,
      EmojiText.message('好[表情：微笑]', style: const TextStyle(fontSize: 16)),
      StickerPanel(onInsert: (e) => selected = e)
    ]))));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<Image>(find.byType(Image))
            .take(4)
            .map((e) => e.width),
        [40, 34, 34, 22]);
    expect(
        (tester.widget<GridView>(find.byType(GridView)).gridDelegate
                as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        6);
    await tester.longPress(find.bySemanticsLabel('发送表情：微笑'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('微笑'), findsOneWidget);
    expect(selected, isNull);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byTooltip('搜索表情'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    final key = find.byTooltip('退格');
    final grid = find.byType(GridView);
    final bounds = tester.getRect(grid);
    final rect = tester.getRect(key);
    expect(rect.bottomRight, bounds.bottomRight);
    expect(rect.width, closeTo(bounds.width / 6, .01));
    expect(rect.height,
        closeTo(tester.getSize(find.bySemanticsLabel('发送表情：微笑')).height, .001));
    await tester.drag(grid, const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(tester.getRect(key), rect);
    await tester.tap(find.text('奶龙'));
    await tester.pumpAndSettle();
    for (final e in chatEmojis.where((e) => e.category == '奶龙')) {
      await tester.tap(find.bySemanticsLabel('发送表情：${e.label}'));
      EmojiText.remember(e.token);
    }
    addTearDown(() => EmojiText.recent.value = []);
    for (final e in chatEmojis.take(20)) {
      EmojiText.remember(e.token);
    }
    await tester.tap(find.text('最近'));
    await tester.pumpAndSettle();
    await tester.drag(grid, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.getRect(key), rect);
    await tester.tap(find.bySemanticsLabel('发送表情：奶龙·你好'));
    expect(selected!.id, 'nailong-hi');
    await tester.tap(find.text('袋鼠'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('发送表情：袋鼠·骑手'));
    expect(selected!.id, 'kangaroo-rider');
    expect(find.text('自定义'), findsNothing);
    expect(find.byTooltip('添加自己的表情'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
