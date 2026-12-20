import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:flutter/material.dart';

typedef AgreementRequest = Future<Object?> Function(
    String action, Map<String, dynamic> data);
typedef _Row = Map<String, dynamic>;

const _ink = Color(0xFF1E1512);
const _bodyColor = Color(0xFF5A4943);
const _valueColor = Color(0xFF362823);
const _orange = Color(0xFFE55529);
const _dangerRed = Color(0xFFD63329);
const _dividerColor = Color(0xFFF0E5DE);
const _cardFill = Color(0xFFFDF9F6);

const _heading = TextStyle(
    fontSize: 23, height: 1.18, fontWeight: FontWeight.w700, color: _ink);
const _body = TextStyle(fontSize: 17, height: 1.32, color: _bodyColor);
const _fieldLabel = TextStyle(
    fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, color: _ink);
const _fieldValue =
    TextStyle(fontSize: 18.5, height: 1.2, color: _valueColor);

String _date(DateTime d) => d.toIso8601String().substring(0, 10);
String _two(int n) => n.toString().padLeft(2, '0');

Widget _panel(
  Widget child, {
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(22, 18, 18, 18),
  double bottomMargin = 20,
}) =>
    Container(
        width: double.infinity,
        margin: EdgeInsets.only(bottom: bottomMargin),
        decoration: BoxDecoration(
            color: _cardFill,
            boxShadow: const [
              BoxShadow(
                  color: Color(0x119E5A38),
                  blurRadius: 12,
                  offset: Offset(0, 4))
            ],
            borderRadius: BorderRadius.circular(22)),
        child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(padding: padding, child: child)));

Widget _button(String title, VoidCallback? tap, {bool showAddIcon = false}) =>
    Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Container(
            height: 61,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(31),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x28E76439),
                      blurRadius: 14,
                      offset: Offset(0, 5))
                ],
                gradient: const LinearGradient(
                    colors: [Color(0xFFFD994F), Color(0xFFE76439)])),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    borderRadius: BorderRadius.circular(31),
                    onTap: tap,
                    child: Center(
                        child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                          if (showAddIcon) ...[
                            const Icon(Icons.add,
                                size: 24, color: Colors.white),
                            const SizedBox(width: 8),
                          ],
                          Text(title,
                              style: const TextStyle(
                                  fontSize: 20,
                                  height: 1.15,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600))
                        ]))))));

Widget _screen(
  BuildContext context,
  String title,
  Widget child, {
  Widget? action,
  Widget? bottom,
}) =>
    ApricotScaffold(
        backgroundGradient: const RadialGradient(
          center: Alignment(0.85, -0.95),
          radius: 1.0,
          colors: [Color(0xFFFDECE2), Color(0xFFFCF2EB)],
        ),
        appBar: AppBar(
            toolbarHeight: 66,
            leadingWidth: 50,
            leading: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 20, color: _ink)),
            title: Text(title,
                style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: _ink)),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            actions: [if (action != null) action]),
        body: SafeArea(
            top: false,
            minimum: bottom != null
                ? const EdgeInsets.only(bottom: 36)
                : EdgeInsets.zero,
            child: Column(children: [
              Expanded(child: child),
              if (bottom != null) bottom
            ])));

class AgreementPage extends StatefulWidget {
  const AgreementPage(
      {super.key,
      required this.partner,
      required this.request,
      this.records = false,
      this.id});
  final String partner;
  final AgreementRequest request;
  final bool records;
  final String? id;
  @override
  State<AgreementPage> createState() => _AgreementState();
}

class _AgreementState extends State<AgreementPage> {
  late Future<List<_Row>> data = _load();
  Future<List<_Row>> _load() async {
    final raw = await widget.request(widget.records ? 'records' : 'list',
        {if (widget.id != null) 'id': widget.id});
    return (raw as List).cast<_Row>();
  }

  Future<void> edit([_Row? item]) async {
    final changed = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _Editor(parent: widget, item: item)));
    if (mounted && changed == true) {
      setState(() {
        data = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => _screen(
      context,
      widget.records ? '执行记录' : '搭子约定',
      FutureBuilder<List<_Row>>(
          future: data,
          builder: (_, state) {
            if (state.hasError) {
              return Center(
                  child: TextButton(
                      onPressed: () => setState(() {
                            data = _load();
                          }),
                      child: const Text('加载失败，点击重试')));
            }
            if (!state.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final rows = state.requireData;
            if (rows.isEmpty) {
              return Align(
                  alignment: const Alignment(0, -0.28),
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 16),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(widget.records ? '暂无执行记录' : '还没有约定',
                            style: const TextStyle(
                                fontSize: 28,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: _ink)),
                        if (!widget.records) ...[
                          const SizedBox(height: 28),
                          Text('试着对${widget.partner}说',
                              style: const TextStyle(
                                  fontSize: 19,
                                  height: 1.35,
                                  color: _valueColor)),
                          const SizedBox(height: 12),
                          const Text('“每天早上九点给我发份早报”',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 19,
                                  height: 1.35,
                                  color: _valueColor))
                        ]
                      ])));
            }
            final now = DateTime.now();
            String day(int i) => rows[i]['sent'].toString().substring(0, 10);
            return ListView.builder(
                padding: EdgeInsets.fromLTRB(
                    16, widget.records ? 30 : 31, 16, 16),
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final r = rows[i];
                  if (widget.records) {
                    final d = day(i);
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (i == 0 || day(i - 1) != d)
                            Padding(
                                padding: EdgeInsets.fromLTRB(
                                    8, i == 0 ? 0 : 24, 8, 19),
                                child: Text(
                                    d == _date(now)
                                        ? '今天'
                                        : d ==
                                                _date(now.subtract(
                                                    const Duration(days: 1)))
                                            ? '昨天'
                                            : d,
                                    style: _heading)),
                          _panel(
                              padding: const EdgeInsets.fromLTRB(
                                  22, 15, 20, 15),
                              bottomMargin: 24,
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Expanded(
                                              child: Text(r['title'],
                                                  style: const TextStyle(
                                                      fontSize: 22.5,
                                                      height: 1.18,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: _ink))),
                                          Text(
                                              r['sent']
                                                  .toString()
                                                  .substring(11),
                                              style: const TextStyle(
                                                  color: _orange,
                                                  fontSize: 19.5,
                                                  height: 1.18,
                                                  fontWeight: FontWeight.w500))
                                        ]),
                                    const SizedBox(height: 12),
                                    Text(r['content'], style: _body)
                                  ]))
                        ]);
                  }
                  return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => edit(r),
                      child: _panel(
                          padding: const EdgeInsets.fromLTRB(22, 18, 12, 19),
                          bottomMargin: 20,
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(r['title'], style: _heading),
                                            const SizedBox(height: 12),
                                            Text(r['content'],
                                                style: _body,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis)
                                          ])),
                                      const SizedBox(width: 8),
                                      const Padding(
                                          padding: EdgeInsets.only(bottom: 10),
                                          child: Icon(
                                              Icons.chevron_right_rounded,
                                              size: 24,
                                              color: _ink))
                                    ]),
                                const SizedBox(height: 17),
                                Row(children: [
                                  const Icon(Icons.schedule,
                                      size: 20, color: _orange),
                                  const SizedBox(width: 7),
                                  Expanded(
                                      child: Text(
                                          "${r['repeat'] == '一次' ? r['start'] : r['repeat']} ${r['clock']}",
                                          style: const TextStyle(
                                              fontSize: 17,
                                              height: 1.2,
                                              fontWeight: FontWeight.w500,
                                              color: _orange)))
                                ])
                              ])));
                });
          }),
      action: widget.records
          ? null
          : Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => AgreementPage(
                              partner: widget.partner,
                              request: widget.request,
                              records: true))),
                  child: const Text('记录',
                      style: TextStyle(
                          color: _orange,
                          fontSize: 18,
                          fontWeight: FontWeight.w600)))),
      bottom: widget.records
          ? null
          : _button('新建约定', () => edit(), showAddIcon: true));
}

class _Editor extends StatefulWidget {
  const _Editor({required this.parent, this.item});
  final AgreementPage parent;
  final _Row? item;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  _Row? get old => widget.item;
  late final text = TextEditingController(text: old?['content']);
  late String clock = old?['clock'] ?? '09:00',
      repeat = old?['repeat'] ?? '每天',
      start = old?['start'] ?? _date(DateTime.now());
  bool busy = false;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> save({bool delete = false}) async {
    if (busy) return;
    if (delete) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                  title: const Text('删除这个约定？'),
                  content: const Text('删除后将不再发送，已有聊天消息会保留。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    TextButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('删除'))
                  ]));
      if (!mounted || ok != true) return;
    }
    setState(() => busy = true);
    try {
      final content = text.text.trim();
      if (!delete && content.isEmpty) throw const FormatException('请填写约定内容');
      if (!delete &&
          repeat == '一次' &&
          !DateTime.parse('$start $clock').isAfter(DateTime.now())) {
        throw const FormatException('请选择未来的日期和时间');
      }
      await widget.parent.request(
          delete
              ? 'delete'
              : old == null
                  ? 'create'
                  : 'update',
          {
            if (old != null) ...{'id': old!['id'], 'version': old!['version']},
            if (!delete) ...{
              'content': content,
              'clock': clock,
              'repeat': repeat,
              'start': start,
              if (content == old?['content']) 'title': old!['title']
            }
          });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(e is FormatException ? e.message : '操作失败，请返回列表刷新后重试')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String name, String value, VoidCallback tap,
          {double height = 66}) =>
      InkWell(
          onTap: tap,
          child: SizedBox(
              height: height,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 15, 0),
                  child: Row(children: [
                    Text(name, style: _fieldLabel),
                    const Spacer(),
                    if (value.isNotEmpty) ...[
                      Text(value, style: _fieldValue),
                      const SizedBox(width: 14),
                    ],
                    const Icon(Icons.chevron_right_rounded,
                        size: 24, color: _ink)
                  ]))));

  @override
  Widget build(BuildContext context) => _screen(
      context,
      old == null ? '新建约定' : '编辑约定',
      ListView(padding: const EdgeInsets.fromLTRB(16, 31, 16, 16), children: [
        _panel(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
            bottomMargin: 22,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('约定内容', style: _heading),
              TextField(
                  controller: text,
                  style: const TextStyle(
                      fontSize: 19.5, height: 1.35, color: _ink),
                  minLines: 2,
                  maxLines: 6,
                  maxLength: 500,
                  decoration: const InputDecoration(
                      hintText: '希望我为你做点什么？',
                      hintStyle: TextStyle(fontSize: 19, color: _bodyColor),
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.only(top: 15, bottom: 0),
                      focusedBorder: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      filled: false))
            ])),
        _panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            bottomMargin: 24,
            Column(children: [
              field('时间', clock, () async {
                final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                        hour: int.parse(clock.substring(0, 2)),
                        minute: int.parse(clock.substring(3))));
                if (mounted && t != null) {
                  setState(() => clock = '${_two(t.hour)}:${_two(t.minute)}');
                }
              }),
              const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 22,
                  endIndent: 22,
                  color: _dividerColor),
              field('重复', repeat, () async {
                final v = await showModalBottomSheet<String>(
                    context: context,
                    builder: (c) => SafeArea(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              for (final x in ['一次', '每天', '工作日'])
                                ListTile(
                                    title: Text(x),
                                    subtitle: x == '工作日'
                                        ? const Text('周一至周五')
                                        : null,
                                    trailing: x == repeat
                                        ? const Icon(Icons.check,
                                            color: _orange)
                                        : null,
                                    onTap: () => Navigator.pop(c, x))
                            ])));
                if (mounted && v != null) setState(() => repeat = v);
              }),
              const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 22,
                  endIndent: 22,
                  color: _dividerColor),
              field('开始日期', start == _date(DateTime.now()) ? '今天' : start,
                  () async {
                final now = DateTime.now();
                final initial = DateTime.parse(start);
                final d = await showDatePicker(
                    context: context,
                    initialDate: initial.isBefore(now) ? now : initial,
                    firstDate: now,
                    lastDate: DateTime(9999, 12, 31));
                if (mounted && d != null) setState(() => start = _date(d));
              })
            ])),
        if (old != null) ...[
          _panel(
              padding: EdgeInsets.zero,
              bottomMargin: 0,
              field(
                  '执行记录',
                  '',
                  () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => AgreementPage(
                              partner: widget.parent.partner,
                              request: widget.parent.request,
                              records: true,
                              id: old!['id']))),
                  height: 64)),
          const SizedBox(height: 60),
          Center(
              child: TextButton(
                  onPressed: busy ? null : () => save(delete: true),
                  child: const Text('删除约定',
                      style: TextStyle(
                          color: _dangerRed,
                          fontSize: 20,
                          fontWeight: FontWeight.w500))))
        ]
      ]),
      bottom: _button(
          busy
              ? '处理中…'
              : old == null
                  ? '创建约定'
                  : '保存修改',
          busy ? null : () => save()));
}
