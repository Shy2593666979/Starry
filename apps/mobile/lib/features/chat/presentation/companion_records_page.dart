import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/companion_reminders.dart';
import 'package:starry/features/chat/data/companion_store.dart';
import 'package:starry/features/chat/presentation/widgets/chat_menu_icon.dart';
import 'package:starry/features/chat/presentation/widgets/diary_mood_selector.dart';
import 'package:flutter/cupertino.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';

enum CompanionRecordKind {
  diary('小记', ChatMenuSymbol.diary),
  promise('约定', ChatMenuSymbol.promise),
  focus('专注', ChatMenuSymbol.focus),
  sleep('入睡', ChatMenuSymbol.sleep);

  const CompanionRecordKind(this.title, this.icon);
  final String title;
  final ChatMenuSymbol icon;
}

class CompanionRecordsPage extends StatefulWidget {
  const CompanionRecordsPage(
      {required this.userId,
      this.conversationId,
      this.partnerName,
      this.partnerRole,
      this.initialKind = CompanionRecordKind.diary,
      super.key});
  final String userId;
  final String? conversationId, partnerName, partnerRole;
  final CompanionRecordKind initialKind;

  @override
  State<CompanionRecordsPage> createState() => _CompanionRecordsPageState();
}

class _CompanionRecordsPageState extends State<CompanionRecordsPage> {
  final _store = CompanionStore();
  Map<String, dynamic> _data = {};
  late CompanionRecordKind _kind = widget.initialKind;
  String _status = 'waiting';
  bool _loading = true, _loadingFirst = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = widget.conversationId == null
          ? await _store.list(widget.userId)
          : <String, dynamic>{
              for (final kind in CompanionRecordKind.values)
                'moments:${widget.conversationId}:${kind.name}':
                    await _store.read(widget.userId,
                        'moments:${widget.conversationId}:${kind.name}')
            };
      if (mounted) {
        setState(() {
          _data = data;
          if (_loadingFirst) {
            _loadingFirst = false;
            final today = DateUtils.dateOnly(DateTime.now());
            if (_records.any((r) => DateUtils.isSameDay(
                DateTime.tryParse(r.entry['time']?.toString() ?? '')?.toLocal(),
                today))) {
              _selectedDay = today;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<({String key, Map<String, dynamic> entry, String partner})>
      get _records {
    final records =
        <({String key, Map<String, dynamic> entry, String partner})>[];
    for (final data in _data.entries) {
      if (!data.key.endsWith(':${_kind.name}') || data.value is! Map) continue;
      final value = data.value as Map;
      for (final raw in value['entries'] as List? ?? []) {
        final entry = Map<String, dynamic>.from(raw as Map);
        if (_kind == CompanionRecordKind.promise &&
            entry['status'] != _status) {
          continue;
        }
        records.add((
          key: data.key,
          entry: {
            ...entry,
            'assistant_role': entry['assistant_role'] ??
                value['assistant_role'] ??
                widget.partnerRole
          },
          partner: value['partner_name'] as String? ?? '搭子'
        ));
      }
    }
    records.sort((first, second) => (second.entry['time'] as String? ?? '')
        .compareTo(first.entry['time'] as String? ?? ''));
    return records;
  }

  Future<void> _add() async {
    final now = DateTime.now();
    final date = _selectedDay ?? now;
    final time =
        DateTime(date.year, date.month, date.day, now.hour, now.minute);
    final key = 'moments:${widget.conversationId ?? "personal"}:diary';
    final partner = (_data[key] as Map?)?['partner_name'] as String? ??
        widget.partnerName ??
        (widget.conversationId == null ? '自己' : '搭子');
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _RecordDetailPage(
                userId: widget.userId,
                dataKey: key,
                partner: partner,
                creating: true,
                kind: CompanionRecordKind.diary,
                entry: {
                  'time': time.toIso8601String(),
                  if (widget.partnerRole != null)
                    'assistant_role': widget.partnerRole,
                  'id': 'diary-${now.microsecondsSinceEpoch}'
                })));
    if (saved == true && mounted) {
      _selectedDay = DateUtils.dateOnly(time);
      _month = _selectedDay!;
      _kind = CompanionRecordKind.diary;
      await _load();
    }
  }

  Future<void> _open(
      String key, Map<String, dynamic> entry, String partner) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _RecordDetailPage(
            userId: widget.userId,
            dataKey: key,
            kind: _kind,
            entry: entry,
            partner: partner)));
    if (changed == true && mounted) await _load();
  }

  DateTime _month = DateUtils.dateOnly(DateTime.now());
  DateTime? _selectedDay;
  bool? _showDays;

  Widget _calendar(Set<DateTime> dates) {
    final c = TodayColors.of(context);
    final expanded = _showDays ?? MediaQuery.sizeOf(context).height >= 700;
    final first = DateTime(_month.year, _month.month);
    final count = DateUtils.getDaysInMonth(first.year, first.month);
    final offset = first.weekday - 1;
    void shift(int by) => setState(() {
          _month = DateTime(first.year, first.month + by);
          _selectedDay = null;
          _showDays = true;
        });
    return TodayGlassCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
        child: Column(children: [
          Row(children: [
            IconButton(
                tooltip: '上个月',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => shift(-1)),
            Expanded(
                child: TextButton(
                    onPressed: () => setState(() => _showDays = !expanded),
                    child: Text('${first.year} 年 ${first.month} 月',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary)))),
            IconButton(
                tooltip: '下个月',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => shift(1)),
          ]),
          if (expanded) ...[
            Row(children: [
              for (final label in '一二三四五六日'.split(''))
                Expanded(
                    child: Center(
                        child: Text(label,
                            style: TextStyle(color: c.textSecondary))))
            ]),
            const SizedBox(height: 5),
            for (int start = 1 - offset; start <= count; start += 7)
              Row(children: [
                for (int day = start; day < start + 7; day++)
                  Expanded(
                      child: day < 1 || day > count
                          ? const SizedBox.shrink()
                          : _day(
                              DateTime(first.year, first.month, day), dates)),
              ]),
          ],
          if (_selectedDay != null &&
              !DateUtils.isSameDay(_selectedDay, DateTime.now()))
            TextButton(
                onPressed: () => setState(() => _selectedDay = null),
                child: Text(
                    '${_selectedDay!.month} 月 ${_selectedDay!.day} 日 · 查看全部日期')),
        ]));
  }

  Widget _day(DateTime day, Set<DateTime> dates) {
    final c = TodayColors.of(context);
    final active = day == _selectedDay;
    final marked = dates.contains(day);
    return Semantics(
        button: true,
        selected: active,
        label: marked ? '有记录' : null,
        child: IconFeedback(
                   size: const Size(36, 30), radius: 18, centered: true,
            onTap: () => setState(() => _selectedDay = active ? null : day),
            child: Center(
                child: Container(
              alignment: Alignment.center,
              width: 36,
              height: 30,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: active ? c.primaryBg : null),
              child: Text('${day.day}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: marked ? FontWeight.w600 : FontWeight.w500,
                      color: active
                          ? (c.isDark ? Colors.black : Colors.white)
                          : c.textPrimary)),
            ))));
  }

  @override
  Widget build(BuildContext context) {
    final all = _records;
    DateTime? dayOf(Map<String, dynamic> entry) {
      final date = DateTime.tryParse(entry['time']?.toString() ?? '');
      return date == null ? null : DateUtils.dateOnly(date.toLocal());
    }

    final dates = all.map((e) => dayOf(e.entry)).whereType<DateTime>().toSet();
    final records = all
        .where((e) => _selectedDay == null || dayOf(e.entry) == _selectedDay)
        .toList();
    return ApricotScaffold(
        appBar: AppBar(
            leading: const BackButton(),
            title: const Text('陪伴记录'),
            centerTitle: true,
            actions: [
              PopupMenuButton<CompanionRecordKind>(
                  tooltip: '记录类型',
                  icon: const Icon(Icons.more_horiz),
                  onSelected: (k) => setState(() {
                        _kind = k;
                        _selectedDay = null;
                      }),
                  itemBuilder: (_) => [
                        for (final k in CompanionRecordKind.values)
                          CheckedPopupMenuItem(
                              value: k,
                              checked: k == _kind,
                              child: Text(k.title))
                      ])
            ]),
        bottomNavigationBar: _loading || _failed
            ? null
            : ApricotFooter(
                bottom: 24,
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: _add, child: const Text('新建记录')))),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(
                    child: TextButton(
                        onPressed: _load, child: const Text('记录加载失败，点击重试')))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                        children: [
                          const TodayPageHero(
                            subtitleSize: 18,
                            fontSize: 32,
                            top: 4,
                            title: '记录我们的陪伴',
                            subtitle: '一起经历的日常、约定与心情。',
                            bottom: 12,
                          ),
                          _calendar(dates),
                          const SizedBox(height: 14),
                          Text(_selectedDay == null ? '全部记录' : '当日时间轴',
                              style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: TodayColors.of(context).textPrimary)),
                          if (_kind == CompanionRecordKind.promise) ...[
                            const SizedBox(height: 12),
                            Wrap(spacing: 9, runSpacing: 9, children: [
                              for (final status in const {
                                'waiting': '进行中',
                                'completed': '已完成',
                                'skipped': '已取消'
                              }.entries)
                                ApricotChip(
                                    label: status.value,
                                    selected: _status == status.key,
                                    onTap: () =>
                                        setState(() => _status = status.key)),
                            ]),
                          ],
                          const SizedBox(height: 14),
                          if (records.isEmpty)
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 42),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ChatMenuIcon(
                                          symbol: _kind.icon, size: 40),
                                      const SizedBox(height: 14),
                                      Text('还没有${_kind.title}记录',
                                          style: ApricotScaffold.h3Style),
                                      const SizedBox(height: 6),
                                      const Text('和搭子一起留下的小事，会收在这里',
                                          style: ApricotScaffold.smallStyle),
                                    ]))
                          else
                            ApricotPanel(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Column(children: [
                                  for (final (index, record)
                                      in records.reversed.indexed)
                                    Builder(builder: (context) {
                                      final c = TodayColors.of(context);
                                      final time = DateTime.tryParse(record
                                                  .entry['time']
                                                  ?.toString() ??
                                              '')
                                          ?.toLocal();
                                      final label = time == null
                                          ? '—'
                                          : _selectedDay == null
                                              ? '${time.month}/${time.day}'
                                              : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                                      return InkWell(
                                          onTap: () => _open(record.key,
                                              record.entry, record.partner),
                                          child: Row(children: [
                                            SizedBox(
                                                width: 19,
                                                height: 66,
                                                child: Stack(
                                                    alignment: Alignment.center,
                                                    children: [
                                                      Positioned(
                                                          top: index == 0
                                                              ? 33
                                                              : 0,
                                                          bottom: index ==
                                                                  records.length -
                                                                      1
                                                              ? 33
                                                              : 0,
                                                          child: Container(
                                                              width: 1,
                                                              color:
                                                                  c.divider)),
                                                      Container(
                                                          height: 9,
                                                          width: 9,
                                                          decoration: BoxDecoration(
                                                              shape: BoxShape
                                                                  .circle,
                                                              color: c
                                                                  .solidSurface,
                                                              border: Border.all(
                                                                  color: c
                                                                      .primaryBg,
                                                                  width: 2)))
                                                    ])),
                                            const SizedBox(width: 6),
                                            SizedBox(
                                                width: 57,
                                                child: Text(label,
                                                    style: TextStyle(
                                                        color: c.textSecondary,
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w500))),
                                            TodayCircleAvatar(
                                                role: record.entry[
                                                            'assistant_role']
                                                        as String? ??
                                                    record.partner,
                                                size: 49),
                                            const SizedBox(width: 10),
                                            Expanded(
                                                child: ApricotRow(
                                                    title: record.entry['text']
                                                            as String? ??
                                                        '',
                                                    subtitle: [
                                                      record.partner,
                                                      if ((record.entry['mood']
                                                                  as String? ??
                                                              '')
                                                          .isNotEmpty)
                                                        record.entry['mood']
                                                    ].join(' · '),
                                                    subtitleLines: 1,
                                                    verticalPadding: 6,
                                                    minHeight: 66,
                                                    showDivider: index <
                                                        records.length - 1))
                                          ]));
                                    })
                                ]))
                        ])));
  }
}

class _RecordDetailPage extends StatefulWidget {
  const _RecordDetailPage(
      {required this.userId,
      required this.dataKey,
      required this.kind,
      required this.entry,
      required this.partner,
      this.creating = false});
  final bool creating;
  final String userId;
  final String dataKey;
  final CompanionRecordKind kind;
  final Map<String, dynamic> entry;
  final String partner;
  @override
  State<_RecordDetailPage> createState() => _RecordDetailPageState();
}

class _RecordDetailPageState extends State<_RecordDetailPage> {
  late final _text =
      TextEditingController(text: widget.entry['text'] as String? ?? '');
  late String _mood = widget.entry['mood'] as String? ?? '还不错';
  late DateTime _time =
      DateTime.tryParse(widget.entry['time'] as String? ?? '') ??
          DateTime.now();
  bool _busy = false;
  bool get _editable =>
      widget.kind == CompanionRecordKind.diary ||
      (widget.kind == CompanionRecordKind.promise &&
          widget.entry['status'] == 'waiting');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    var selected = _time.isAfter(DateTime.now())
        ? _time
        : DateTime.now().add(const Duration(minutes: 5));
    await showModalBottomSheet<void>(
        context: context,
        builder: (sheet) => SafeArea(
            child: SizedBox(
                height: 310,
                child: Column(children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                            onPressed: () => Navigator.pop(sheet),
                            child: const Text('取消')),
                        const Text('约好一个时间'),
                        TextButton(
                            onPressed: () {
                              setState(() => _time = selected);
                              Navigator.pop(sheet);
                            },
                            child: const Text('确定')),
                      ]),
                  Expanded(
                      child: CupertinoDatePicker(
                          initialDateTime: selected,
                          minimumDate: DateTime.now(),
                          use24hFormat: true,
                          onDateTimeChanged: (value) => selected = value)),
                ]))));
  }

  Future<void> _save([String? status]) async {
    if (_busy) return;
    final content = _text.text.trim();
    if (content.isEmpty) {
      showCenterToast(context, '先写下一点内容吧');
      return;
    }
    final promise = widget.kind == CompanionRecordKind.promise;
    final nextStatus = status ?? widget.entry['status'];
    if (promise && nextStatus == 'waiting' && !_time.isAfter(DateTime.now())) {
      showCenterToast(context, '请选择未来的约定时间');
      return;
    }
    setState(() => _busy = true);
    final store = CompanionStore();
    final reminders = CompanionReminders();
    Map<String, dynamic>? original;
    try {
      final raw = await store.read(widget.userId, widget.dataKey);
      if (raw is! Map && !(widget.creating && raw == null)) {
        throw StateError('记录不存在');
      }
      final data = raw == null
          ? <String, dynamic>{'partner_name': widget.partner, 'entries': []}
          : Map<String, dynamic>.from(raw as Map);
      original = Map<String, dynamic>.from(data);
      final entries = (data['entries'] as List)
          .map((value) => Map<String, dynamic>.from(value as Map))
          .toList();
      if (widget.creating) entries.insert(0, widget.entry);
      final index =
          entries.indexWhere((value) => value['id'] == widget.entry['id']);
      if (index < 0) throw StateError('记录不存在');
      entries[index] = {
        ...entries[index],
        'text': content,
        if (promise) ...{'time': _time.toIso8601String(), 'status': nextStatus},
        if (!promise) 'mood': _mood
      };
      data['entries'] = entries;
      await store.write(widget.userId, widget.dataKey, data);
      if (promise) {
        if (nextStatus == 'waiting') {
          await reminders.schedule(
              id: widget.entry['id'] as String,
              title: '${widget.partner}的小约定',
              body: content,
              time: _time);
        } else {
          await reminders.cancel(widget.entry['id'] as String);
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (original != null) {
        try {
          await store.write(widget.userId, widget.dataKey, original);
        } catch (_) {}
      }
      if (mounted) showCenterToast(context, '保存失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${_time.year}/${_time.month}/${_time.day} ${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    return PopScope(
        canPop: !_busy,
        child: ApricotScaffold(
            appBar: AppBar(
                title:
                    Text(widget.creating ? '新建记录' : '${widget.kind.title}详情'),
                centerTitle: true),
            body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  ApricotPanel(
                      featured: true,
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        ChatMenuIcon(symbol: widget.kind.icon, size: 40),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(widget.kind.title,
                                  style: ApricotScaffold.h2Style),
                              const SizedBox(height: 2),
                              Text('和 ${widget.partner}',
                                  style: ApricotScaffold.smallStyle),
                            ]))
                      ])),
                  const SizedBox(height: 12),
                  if (widget.kind == CompanionRecordKind.diary) ...[
                    DiaryMoodSelector(
                        value: _mood,
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _mood = value)),
                    const SizedBox(height: 12),
                  ],
                  if (_editable)
                    ApricotFieldBox(
                        label: '${widget.kind.title}内容',
                        child: TextField(
                            controller: _text,
                            readOnly: _busy,
                            minLines: 3,
                            maxLines: null,
                            maxLength: widget.kind == CompanionRecordKind.diary
                                ? 2000
                                : 200,
                            style: const TextStyle(
                                fontSize: 16,
                                height: 1.6,
                                color: ApricotScaffold.ink),
                            decoration: const InputDecoration(
                                counterText: '',
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none)))
                  else
                    ApricotPanel(
                        padding: const EdgeInsets.all(18),
                        child: Text(_text.text,
                            style: const TextStyle(
                                fontSize: 16,
                                height: 1.8,
                                color: ApricotScaffold.ink))),
                  if (widget.kind == CompanionRecordKind.promise) ...[
                    const SizedBox(height: 12),
                    ApricotPanel(
                        child: ApricotRow(
                            title: '约定时间',
                            trailingText: timeStr,
                            showChevron: _editable,
                            showDivider: false,
                            onTap: _editable && !_busy ? _pickTime : null)),
                  ],
                  if (_busy)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: LinearProgressIndicator()),
                  if (_editable &&
                      widget.kind == CompanionRecordKind.promise) ...[
                    const SizedBox(height: 12),
                    ApricotPanel(
                        child: Column(children: [
                      ApricotRow(
                          title: '晚点再说（15 分钟后）',
                          onTap: _busy
                              ? null
                              : () {
                                  setState(() => _time = DateTime.now()
                                      .add(const Duration(minutes: 15)));
                                  _save();
                                }),
                      ApricotRow(
                          title: '完成了',
                          onTap: _busy ? null : () => _save('completed')),
                      ApricotRow(
                          title: '取消约定',
                          showDivider: false,
                          onTap: _busy ? null : () => _save('skipped')),
                    ])),
                  ],
                  if ((widget.entry['reply'] as String? ?? '').isNotEmpty) ...[
                    ApricotSplitHeader('${widget.partner}的回应'),
                    ApricotPanel(
                        padding: const EdgeInsets.all(18),
                        child: Text(widget.entry['reply'] as String,
                            style: ApricotScaffold.paragraphStyle)),
                  ],
                ]),
            bottomNavigationBar: _editable
                ? ApricotFooter(
                    bottom: 24,
                    child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                            onPressed: _busy ? null : () => _save(),
                            child: Text(widget.creating ? '保存记录' : '保存修改'))))
                : null));
  }
}
