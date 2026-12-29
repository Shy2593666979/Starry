import 'package:starry/core/design/sketch_controls.dart';
import 'package:flutter/material.dart';
import 'package:starry/core/theme/today_theme.dart';

class ChatRecordRow extends StatelessWidget {
  const ChatRecordRow(
      {required this.title,
      required this.avatar,
      required this.preview,
      required this.time,
      required this.onTap,
      this.query = '',
      this.divider = true,
      super.key});
  final String title, preview, query;
  final Widget avatar;
  final DateTime? time;
  final bool divider;
  final VoidCallback onTap;
  String _timestamp() {
    final d = time?.toLocal();
    if (d == null || d.year <= 1970) return '';
    final now = DateTime.now();
    if (DateUtils.isSameDay(now, d)) {
      return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    if (DateUtils.isSameDay(DateTime(now.year, now.month, now.day - 1), d)) {
      return '昨天';
    }
    return d.year == now.year
        ? '${d.month}/${d.day}'
        : '${d.year}/${d.month}/${d.day}';
  }

  Widget _summary(BuildContext context) {
    final c = TodayColors.of(context);
    final text = preview.replaceAll(RegExp(r'\s+'), ' ');
    final style = TextStyle(
        fontSize: 16.5,
        height: 1.35,
        fontWeight: FontWeight.w400,
        color: c.textSecondary);
    if (query.isEmpty) {
      return Text(text,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    }
    final matches =
        RegExp(RegExp.escape(query), caseSensitive: false).allMatches(text);
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in matches) {
      if (spans.isEmpty && match.start > 0) {
        final prefix = text.substring(0, match.start).characters;
        if (prefix.length > 9) {
          spans.add(TextSpan(text: '…${prefix.skip(prefix.length - 7)}'));
        } else {
          spans.add(TextSpan(text: prefix.toString()));
        }
      } else {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      spans.add(TextSpan(
          text: match[0],
          style: const TextStyle(
              backgroundColor: Color(0xffffe481),
              color: Color(0xff14243b),
              fontWeight: FontWeight.w600)));
      start = match.end;
    }
    spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(TextSpan(children: spans),
        style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return InkWell(
        onTap: onTap,
        child: Container(
            constraints: const BoxConstraints(minHeight: 82),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
                border: divider
                    ? Border(bottom: BorderSide(color: c.divider))
                    : null),
            child: Row(children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600))),
                      Text(_timestamp(),
                          style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w400))
                    ]),
                    const SizedBox(height: 3),
                    _summary(context)
                  ])),
              const SizedBox(width: 6),
              TodayIcon(TodaySymbol.chevronRight,
                  size: 22, color: c.textPrimary)
            ])));
  }
}

class ChatSearchHeader extends StatelessWidget {
  const ChatSearchHeader(
      {required this.input,
      required this.focus,
      required this.onSearch,
      required this.reset,
      required this.count,
      this.hint = '搜索聊天内容',
      super.key});
  final TextEditingController input;
  final FocusNode focus;
  final ValueChanged<String> onSearch;
  final VoidCallback reset;
  final int count;
  final String hint;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Column(children: [
      if (MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom >
          530)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: TodayPageHero(
            fontSize: 36,
            subtitleSize: 19,
            top: 19,
            title: '查找聊天记录',
            subtitle: '输入关键词，快速找到相关内容。',
            bottom: 24,
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: TodayGlassCard(
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          child: Row(
            children: [
              sketchIcon('search', 24),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  autofocus: true,
                  controller: input,
                  focusNode: focus,
                  onSubmitted: (_) => focus.unfocus(),
                  maxLength: 200,
                  onChanged: onSearch,
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: hint,
                    suffixIconConstraints:
                        const BoxConstraints(maxHeight: 44, maxWidth: 44),
                    suffixIcon: input.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空关键词',
                            onPressed: reset,
                            icon: const Icon(Icons.cancel, size: 21)),
                    hintStyle: TextStyle(
                      fontSize: 16,
                      color: c.textSecondary,
                    ),
                    counterText: '',
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (count > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '找到 $count 条相关记录',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary),
            ),
          ),
        ),
    ]);
  }
}
