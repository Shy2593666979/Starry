import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Future<DateTime?> showBirthdayPicker(BuildContext context,
    {DateTime? initialDate}) {
  FocusScope.of(context).unfocus();
  return Navigator.of(context).push<DateTime>(MaterialPageRoute(
      builder: (_) => BirthdayPickerSheet(initialDate: initialDate)));
}

class BirthdayPickerSheet extends StatefulWidget {
  const BirthdayPickerSheet({this.initialDate, super.key});
  final DateTime? initialDate;

  @override
  State<BirthdayPickerSheet> createState() => _BirthdayPickerSheetState();
}

class _BirthdayPickerSheetState extends State<BirthdayPickerSheet> {
  final _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _selected;
  late final List<FixedExtentScrollController> _controllers;

  int get _lastMonth => _selected.year == _today.year ? _today.month : 12;
  int get _lastDay =>
      _selected.year == _today.year && _selected.month == _today.month
          ? _today.day
          : DateTime(_selected.year, _selected.month + 1, 0).day;

  @override
  void initState() {
    super.initState();
    final initial = DateUtils.dateOnly(widget.initialDate ?? DateTime(2000));
    _selected = initial.isAfter(_today)
        ? _today
        : initial.isBefore(DateTime(1900))
            ? DateTime(1900)
            : initial;
    _controllers = [
      FixedExtentScrollController(initialItem: _selected.year - 1900),
      FixedExtentScrollController(initialItem: _selected.month - 1),
      FixedExtentScrollController(initialItem: _selected.day - 1),
    ];
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _change(int column, int index) {
    final year = column == 0 ? 1900 + index : _selected.year;
    final monthLimit = year == _today.year ? _today.month : 12;
    final month =
        (column == 1 ? index + 1 : _selected.month).clamp(1, monthLimit);
    final dayLimit = year == _today.year && month == _today.month
        ? _today.day
        : DateTime(year, month + 1, 0).day;
    final day = (column == 2 ? index + 1 : _selected.day).clamp(1, dayLimit);
    setState(() => _selected = DateTime(year, month, day));
    final indices = [year - 1900, month - 1, day - 1];
    for (var position = 0; position < _controllers.length; position++) {
      if (position != column &&
          _controllers[position].hasClients &&
          _controllers[position].selectedItem != indices[position]) {
        _controllers[position].jumpToItem(indices[position]);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final short = MediaQuery.sizeOf(context).height < 670;
    return ApricotScaffold(
        appBar: AppBar(title: const Text('星语'), centerTitle: true),
        body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            children: [
              TodayPageHero(
                  title: '选择生日',
                  subtitle: '设置后更容易认识同龄的朋友。',
                  fontSize: 35,
                  subtitleSize: 20.5,
                  top: short ? 4 : 39,
                  bottom: 28),
              TodayGlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ApricotRow(
                      title: '生日',
                      minHeight: 76,
                      showDivider: false,
                      trailingText:
                          "${_selected.year} 年 ${_selected.month.toString().padLeft(2, '0')} 月 ${_selected.day.toString().padLeft(2, '0')} 日",
                      onTap: () => Navigator.pop(context, _selected)))
            ]),
        bottomNavigationBar: Container(
            decoration: BoxDecoration(
                color: c.isDark ? c.paper : const Color(0xF5FFFBFE),
                image: c.isDark ? null : inkPaperTexture,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24))),
            child: SafeArea(
                top: false,
                child: Padding(
                    padding: EdgeInsets.fromLTRB(14, 16, 14, short ? 8 : 64),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        height: 36,
                        child: Row(
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                textStyle:
                                    Theme.of(context).textTheme.labelLarge,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: const Size(44, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: Text(
                                '取消',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '选择生日',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                textStyle:
                                    Theme.of(context).textTheme.labelLarge,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: const Size(44, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  Navigator.pop(context, _selected),
                              child: Text(
                                '完成',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: c.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: short ? 164 : 220,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color:
                                    c.isDark ? c.soft : const Color(0xFFE6EFFB),
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            Row(children: [
                              for (var column = 0; column < 3; column++) ...[
                                Expanded(
                                  child: CupertinoPicker.builder(
                                    scrollController: _controllers[column],
                                    itemExtent: 44,
                                    diameterRatio: 100,
                                    squeeze: 1,
                                    selectionOverlay: const SizedBox.shrink(),
                                    childCount: [
                                      _today.year - 1900 + 1,
                                      _lastMonth,
                                      _lastDay
                                    ][column],
                                    onSelectedItemChanged: (index) =>
                                        _change(column, index),
                                    itemBuilder: (_, index) {
                                      final selected = [
                                            _selected.year - 1900,
                                            _selected.month - 1,
                                            _selected.day - 1
                                          ][column] ==
                                          index;
                                      return Center(
                                        child: Text(
                                          column == 0
                                              ? '${1900 + index} 年'
                                              : '${(index + 1).toString().padLeft(2, '0')} ${column == 1 ? '月' : '日'}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyLarge
                                              ?.copyWith(
                                                fontSize: selected ? 21 : 19,
                                                fontWeight: selected
                                                    ? FontWeight.w800
                                                    : FontWeight.w500,
                                                color: selected
                                                    ? c.textPrimary
                                                    : c.textPrimary,
                                              ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ]
                            ]),
                          ],
                        ),
                      ),
                    ])))));
  }
}
