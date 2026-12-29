import 'package:starry/features/stickers/chat_emoji.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:starry/features/stickers/sticker.dart';

class StickerScope extends InheritedWidget {
  const StickerScope({required this.gateway, required super.child, super.key});
  final StickerGateway gateway;
  static StickerGateway? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StickerScope>()?.gateway;
  @override
  bool updateShouldNotify(StickerScope oldWidget) =>
      gateway != oldWidget.gateway;
}

class StickerArt extends StatelessWidget {
  const StickerArt(this.sticker, {this.size = 120, super.key});
  final ChatSticker sticker;
  final double size;
  @override
  Widget build(BuildContext context) {
    final gateway = StickerScope.maybeOf(context);
    return SizedBox.square(
        dimension: size,
        child: gateway == null
            ? const Icon(Icons.image_outlined, color: StarryPalette.muted)
            : Image.network(gateway.stickerImageUrl(sticker.id),
                headers: {
                  if (gateway.stickerToken != null)
                    'Authorization': 'Bearer ${gateway.stickerToken}'
                },
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: StarryPalette.muted)));
  }
}

class StickerMessageView extends StatelessWidget {
  const StickerMessageView(this.sticker, {super.key});
  final ChatSticker sticker;
  @override
  Widget build(BuildContext context) {
    final emoji = sticker.replacement;
    if (emoji != null) {
      return Semantics(
          label: '表情：${sticker.label}',
          excludeSemantics: true,
          child: EmojiText.art(emoji, 40));
    }
    return Semantics(
        label: '表情：${sticker.label}',
        child: SizedBox(
            width: 140,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              StickerArt(sticker),
              Text(sticker.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF67554F),
                      height: 1.25,
                      shadows: [
                        Shadow(color: Colors.white, blurRadius: 2),
                        Shadow(color: Colors.white, blurRadius: 4)
                      ]))
            ])));
  }
}

class StickerPanel extends StatefulWidget {
  const StickerPanel(
      {required this.onInsert,
      this.onBackspace,
      this.enabled = true,
      super.key});
  final ValueChanged<ChatEmoji> onInsert;
  final VoidCallback? onBackspace;
  final bool enabled;
  @override
  State<StickerPanel> createState() => _StickerPanelState();
}

class _StickerPanelState extends State<StickerPanel> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const tabs = ['全部', '最近', '小黄豆', '互动', '奶龙', '奶蛙', '袋鼠', '趣味'];
  String tab = '全部';
  void _select(String name) {
    setState(() {
      tab = name;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Widget _cell(ChatEmoji e) {
    return Semantics(
        label: '发送表情：${e.label}',
        button: true,
        excludeSemantics: true,
        child: Tooltip(
            richMessage: WidgetSpan(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              EmojiText.art(e, 72),
              Text(e.label,
                  style: const TextStyle(color: Colors.white, fontSize: 12))
            ])),
            preferBelow: false,
            verticalOffset: 28,
            child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.enabled ? () => widget.onInsert(e) : null,
                child: Center(child: EmojiText.art(e, 38)))));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xFFFF997D) : StarryPalette.primary;
    final muted = dark ? Colors.white70 : StarryPalette.muted;
    return SizedBox(
        height: math.min(300, MediaQuery.sizeOf(context).height * .39),
        child: Material(
            type: MaterialType.transparency,
            child: Column(children: [
              SizedBox(
                  height: 44,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(children: [
                        for (final name in tabs)
                          Expanded(
                              flex: name.length,
                              child: Semantics(
                                  selected: tab == name,
                                  button: true,
                                  child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _select(name),
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(name,
                                                    style: TextStyle(
                                                        fontSize: 14,
                                                        height: 1.4,
                                                        fontWeight: tab == name
                                                            ? FontWeight.w600
                                                            : FontWeight.w400,
                                                        color: tab == name
                                                            ? accent
                                                            : muted))),
                                            const SizedBox(height: 5),
                                            AnimatedContainer(
                                                duration: const Duration(
                                                    milliseconds: 160),
                                                curve: Curves.easeOut,
                                                width: tab == name ? 16 : 0,
                                                height: 3,
                                                decoration: BoxDecoration(
                                                    color: accent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            2)))
                                          ]))))
                      ]))),
              Expanded(
                  child: ValueListenableBuilder<List<ChatEmoji>>(
                      valueListenable: EmojiText.recent,
                      builder: (context, recent, _) {
                        final items = tab == '全部'
                            ? chatEmojis
                            : tab == '最近'
                                ? recent
                                : chatEmojis
                                    .where((e) => e.category == tab)
                                    .toList();
                        return _grid(items, muted);
                      }))
            ])));
  }

  Widget _grid(List<ChatEmoji> items, Color muted) {
    final count = items.length;
    const columns = 6;
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: LayoutBuilder(builder: (context, constraints) {
          final rows = math.max(1, (constraints.maxHeight / 46).floor());
          final cell = Size(
              constraints.maxWidth / columns, constraints.maxHeight / rows);
          return Stack(fit: StackFit.expand, children: [
            if (items.isEmpty)
              const Center(child: Text('发送过的表情会出现在这里'))
            else
              GridView.builder(
                  controller: _scroll,
                  // A full final row needs room to scroll above the pinned key.
                  padding: EdgeInsets.only(
                      bottom: count % columns == 0 ? cell.height : 0),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns, mainAxisExtent: cell.height),
                  itemCount: count,
                  itemBuilder: (context, i) {
                    final item = _cell(items[i]);
                    if ((i + 1) % columns != 0) return item;
                    // Only fade the last column as it passes the transparent key.
                    final relativeRow = i ~/ columns - rows + 1;
                    return AnimatedBuilder(
                        animation: _scroll,
                        child: item,
                        builder: (context, child) {
                          final scroll =
                              _scroll.hasClients ? _scroll.offset : 0.0;
                          final distance =
                              (relativeRow * cell.height - scroll).abs();
                          if (distance >= 34) return child!;
                          final factor = ((distance - 12) / 22).clamp(0.0, 1.0);
                          return IgnorePointer(
                              ignoring: factor < .5,
                              child: Opacity(
                                  opacity: factor,
                                  child: Transform.scale(
                                      scale: factor, child: child)));
                        });
                  }),
            Positioned(
                right: 0,
                bottom: 0,
                width: cell.width,
                height: cell.height,
                child: IconButton(
                    tooltip: '退格',
                    padding: EdgeInsets.zero,
                    color: muted,
                    onPressed: widget.enabled ? widget.onBackspace : null,
                    icon: const Icon(Icons.backspace_outlined, size: 23)))
          ]);
        }));
  }
}
