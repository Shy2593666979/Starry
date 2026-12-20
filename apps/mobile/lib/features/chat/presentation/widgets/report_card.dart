import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:bingo/core/config/app_config.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/chat/data/reply_audio_player.dart';
import 'package:bingo/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _ink = Color(0xff301910);
const _orange = Color(0xffff801e);
const _line = Color(0xffeee5df);
typedef ReportData = Map<String, dynamic>;

String _kind(String title) => ['早报', '日报', '周报', '晚报', '资讯', '新闻', '月报']
    .firstWhere(title.endsWith, orElse: () => '简报');

class ReportCard extends StatefulWidget {
  const ReportCard(
      {required this.id, required this.token, this.fetch, super.key});
  final String id;
  final String? token;
  final Future<ReportData> Function()? fetch;
  @override
  State<ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<ReportCard> {
  late Future<ReportData> data = _load();
  Future<ReportData> _load() {
    final cached = ChatMapCache.get(widget.token, 'report', widget.id);
    return cached == null ? _fetch() : SynchronousFuture(cached);
  }

  Future<ReportData> _fetch() async {
    if (widget.fetch != null) return widget.fetch!();
    final api = HttpApiGateway(config: AppConfig.fromEnvironment())
      ..accessToken = widget.token;
    try {
      final id = widget.id;
      final token = widget.token;
      final result = await api.report(id);
      ChatMapCache.put(token, 'report', id, result);
      return result;
    } finally {
      api.close();
    }
  }

  @override
  void didUpdateWidget(ReportCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.token != widget.token) {
      data = _load();
    }
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
      constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).width * .79).clamp(0, 420)),
      child: Material(
          color: Colors.white,
          elevation: 1.5,
          shadowColor: const Color(0x25ac754e),
          borderRadius: BorderRadius.circular(19),
          clipBehavior: Clip.antiAlias,
          child: FutureBuilder<ReportData>(
              future: data,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                      onPressed: () => setState(() => data = _load()),
                      child: const Text('简报加载失败，点击重试'));
                }
                final report = snapshot.data;
                if (report == null) {
                  return const SizedBox(
                      height: 110, child: ColoredBox(color: Color(0xffffe8d7)));
                }
                return InkWell(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => ReportPage(
                                report: report,
                                id: widget.id,
                                token: widget.token))),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                              padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
                              child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(17)),
                                  child: _Cover(report))),
                          Padding(
                              padding: const EdgeInsets.fromLTRB(23, 8, 20, 0),
                              child: Column(children: [
                                for (final item
                                    in (report['items'] as List).take(3))
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 6),
                                      child: Row(children: [
                                        const CircleAvatar(
                                            radius: 4,
                                            backgroundColor: _orange),
                                        const SizedBox(width: 9),
                                        Expanded(
                                            child: Text(item['title'],
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    color: Color(0xff211d1b),
                                                    fontSize: 17,
                                                    height: 1.35,
                                                    fontWeight:
                                                        FontWeight.w600)))
                                      ])),
                                const SizedBox(height: 15),
                                const Divider(height: 1, color: _line),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    child: Row(children: [
                                      Expanded(
                                          child: Text(
                                              '共 ${(report["items"] as List).length} 条资讯，查看全部',
                                              style: const TextStyle(
                                                  color: _ink,
                                                  fontSize: 16,
                                                  fontWeight:
                                                      FontWeight.w600))),
                                      const Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 16,
                                          color: _ink)
                                    ]))
                              ]))
                        ]));
              })));
}

class _Cover extends StatelessWidget {
  const _Cover(this.report, {this.full = false});
  final ReportData report;
  final bool full;
  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(report['date']);
    final items = report['items'] as List;
    final minutes =
        (items.fold<int>(0, (sum, i) => sum + (i['body'] as String).length) /
                260)
            .ceil()
            .clamp(2, 99);
    return AspectRatio(
        aspectRatio: full ? 2.28 : 2.5,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          return Stack(fit: StackFit.expand, children: [
            Image.asset(_coverAsset, fit: BoxFit.fill),
            Positioned(
                left: w * .083,
                top: 0,
                bottom: full ? w * .055 : w * .05,
                width: w * .46,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                        width: w * .46,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(report['title'],
                                      style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          shadows: const [
                                            Shadow(
                                                color: Color(0xff581b09),
                                                offset: Offset(.7, 0))
                                          ],
                                          color: const Color(0xff581b09),
                                          fontSize: w * (full ? 0.105 : .11),
                                          height: 1.18,
                                          letterSpacing: 1))),
                              SizedBox(height: w * .016),
                              FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                      '${date.month}月${date.day}日${full ? "  星期${'一二三四五六日'[date.weekday - 1]}" : ""}',
                                      style: TextStyle(
                                          fontSize: w * (full ? 0.047 : .054),
                                          color: const Color(0xff571e10),
                                          height: 1.3,
                                          fontWeight: FontWeight.bold))),
                              if (full) ...[
                                SizedBox(height: w * .018),
                                Text('${items.length} 条资讯  ·  约 $minutes 分钟',
                                    style: TextStyle(
                                        fontSize: w * .036,
                                        color: const Color(0xff63361d)))
                              ]
                            ]))))
          ]);
        }));
  }
}

class _ReportIcon extends CustomPainter {
  const _ReportIcon({this.share = false, this.saved = false});
  final bool share, saved;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = saved ? const Color(0xffe25d29) : const Color(0xff4c2b21)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    final path = Path();
    if (share) {
      path
        ..moveTo(11, 13)
        ..lineTo(11, 2.5)
        ..moveTo(6.8, 6.6)
        ..lineTo(11, 2.5)
        ..lineTo(15.2, 6.6)
        ..moveTo(6.3, 9.5)
        ..lineTo(5.5, 9.5)
        ..quadraticBezierTo(3, 9.5, 3, 12)
        ..lineTo(3, 17)
        ..quadraticBezierTo(3, 19.5, 5.5, 19.5)
        ..lineTo(16.5, 19.5)
        ..quadraticBezierTo(19, 19.5, 19, 17)
        ..lineTo(19, 12)
        ..quadraticBezierTo(19, 9.5, 16.5, 9.5)
        ..lineTo(15.7, 9.5);
    } else {
      path
        ..moveTo(4.5, 18.8)
        ..lineTo(4.5, 5.5)
        ..quadraticBezierTo(4.5, 2.5, 7.5, 2.5)
        ..lineTo(14.5, 2.5)
        ..quadraticBezierTo(17.5, 2.5, 17.5, 5.5)
        ..lineTo(17.5, 18.8)
        ..quadraticBezierTo(17.5, 20, 16.4, 19.4)
        ..lineTo(11, 16.1)
        ..lineTo(5.6, 19.4)
        ..quadraticBezierTo(4.5, 20, 4.5, 18.8)
        ..close();
      if (saved) {
        canvas.drawPath(path, Paint()..color = pen.color);
      }
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_ReportIcon old) =>
      old.share != share || old.saved != saved;
}

class ReportPage extends StatefulWidget {
  const ReportPage(
      {super.key, required this.report, required this.id, required this.token});
  final ReportData report;
  final String id;
  final String? token;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  static const device = MethodChannel('bingo/device_tools');
  final player = ReplyAudioPlayer();
  late final api = HttpApiGateway(config: AppConfig.fromEnvironment())
    ..accessToken = widget.token;
  int generation = 0;
  bool playing = false, busy = false;
  ReportData get report => widget.report;
  List get items => report['items'];
  @override
  void dispose() {
    generation++;
    api.stopGroupSpeech();
    player.stop();
    api.close();
    super.dispose();
  }

  void error(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> launch(String action, String value) async {
    try {
      await device.invokeMethod<void>(action, value);
    } on Exception {
      error('暂时无法打开，请稍后再试');
    }
  }

  Future<void> bookmark() async {
    if (busy) return;
    busy = true;
    final value = report['bookmarked'] != true;
    try {
      await api.bookmarkReport(widget.id, value);
      if (mounted) setState(() => report['bookmarked'] = value);
    } catch (_) {
      error('收藏状态更新失败');
    } finally {
      busy = false;
    }
  }

  Future<void> listen() async {
    final current = ++generation;
    setState(() => playing = !playing);
    if (!playing) {
      api.stopGroupSpeech();
      await player.stop();
      return;
    }
    try {
      var heard = false;
      await for (final chunk in api.reportSpeech(widget.id)) {
        if (generation != current) return;
        if (chunk.isEmpty) continue;
        heard = true;
        await player.add(chunk);
      }
      if (generation != current) return;
      if (!heard) throw StateError('empty speech');
      await player.finish();
    } catch (_) {
      if (generation == current) {
        await player.stop();
        error('暂时无法朗读，请稍后再试');
      }
    } finally {
      if (generation == current && mounted) setState(() => playing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind(report['title']);
    final share = [
      '${report["title"]} · ${report["date"]}',
      for (final i in items)
        [i['title'], i['body'], if (i['source'] != null) i['source']].join('\n')
    ].join('\n\n');
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
            backgroundColor: const Color(0xffffdacd),
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.dark
                .copyWith(statusBarColor: Colors.transparent),
            flexibleSpace: const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                  Color(0xfffddacf),
                  Color(0xfffdcbbf),
                  Color(0xfffebbb2)
                ])),
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x9ffff7ee), Color(0x00fff7ee)])))),
            foregroundColor: _ink,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            toolbarHeight: 50,
            leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21),
                onPressed: () => Navigator.maybePop(context)),
            actions: [
              Stack(alignment: Alignment.center, children: [
                Positioned.fill(
                    top: 6,
                    bottom: 6,
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: const Color(0x99fffaf6),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: const Color(0x99ffffff), width: .8)))),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: report['bookmarked'] == true ? '取消收藏' : '收藏',
                      onPressed: bookmark,
                      icon: CustomPaint(
                          size: const Size.square(22),
                          painter: _ReportIcon(
                              saved: report['bookmarked'] == true))),
                  const SizedBox(
                      height: 16,
                      child: VerticalDivider(
                          width: 1, thickness: .8, color: Color(0x305c2a18))),
                  IconButton(
                      tooltip: '分享',
                      onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            backgroundColor: const Color(0xfffcf5ed),
                            clipBehavior: Clip.antiAlias,
                            builder: (_) =>
                                _ReportExport(report: report, text: share),
                          ),
                      icon: const CustomPaint(
                          size: Size.square(22),
                          painter: _ReportIcon(share: true))),
                ])
              ]),
              const SizedBox(width: 14)
            ]),
        body: SafeArea(
            top: false,
            child: ListView(padding: EdgeInsets.zero, children: [
              _Cover(report, full: true),
              Padding(
                  padding: const EdgeInsets.fromLTRB(17, 17, 17, 10),
                  child: Material(
                      color: const Color(0xffffe5d5),
                      borderRadius: BorderRadius.circular(22),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                          onTap: listen,
                          child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 15, vertical: 8),
                              child: Row(children: [
                                CircleAvatar(
                                    radius: 17,
                                    backgroundColor: _orange,
                                    child: Icon(
                                        playing
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 26)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Text(
                                        playing
                                            ? '停止朗读'
                                            : '听${report["name"]}读$kind',
                                        style: const TextStyle(
                                            color: _ink,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18))),
                                for (final h in [8, 16, 24, 16, 8])
                                  Container(
                                      height: h.toDouble(),
                                      width: 3,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 2),
                                      decoration: BoxDecoration(
                                          color: _orange,
                                          borderRadius:
                                              BorderRadius.circular(2)))
                              ]))))),
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, indent: 20, endIndent: 16, color: _line),
                _Article(items[i],
                    onOpen: (url) => launch('openReportSource', url)),
              ],
              const SizedBox(height: 32)
            ])));
  }
}

class _Article extends StatelessWidget {
  const _Article(this.item, {this.onOpen});
  final ReportData item;
  final ValueChanged<String>? onOpen;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 15, 13),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            margin: const EdgeInsets.only(top: 4, right: 12),
            width: 5,
            height: 22,
            decoration: BoxDecoration(
                color: _orange, borderRadius: BorderRadius.circular(4))),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item['title'],
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                  color: _ink)),
          const SizedBox(height: 7),
          Text(item['body'],
              style: const TextStyle(
                  fontSize: 15.5, height: 1.62, color: Color(0xff211d1b))),
          if (item['photo'] case final String url when url.isNotEmpty)
            Image(
                image: _photoProvider(url),
                width: double.infinity,
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, sync) => frame == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 215),
                                child: child))),
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          if (item['source'] case final String source)
            if (onOpen == null)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(Uri.tryParse(source)?.host ?? '',
                      style: const TextStyle(
                          color: Color(0xff716c68), fontSize: 13)))
            else
              InkWell(
                  onTap: () => onOpen!(source),
                  child: const Padding(
                      padding: EdgeInsets.only(top: 6, bottom: 3),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('查看来源 ',
                            style: TextStyle(
                                color: Color(0xff716c68), fontSize: 14)),
                        Icon(Icons.north_east_rounded,
                            color: Color(0xff716c68), size: 16)
                      ])))
        ]))
      ]));
}

const _reportQr = 'assets/images/report_qr.png';
const _coverAsset = 'assets/entertainment/report.webp';
ImageProvider _photoProvider(String url) =>
    ResizeImage(NetworkImage(url), width: 1000);

class _ReportExport extends StatefulWidget {
  const _ReportExport({required this.report, required this.text});
  final ReportData report;
  final String text;
  @override
  State<_ReportExport> createState() => _ReportExportState();
}

class _ReportExportState extends State<_ReportExport> {
  final boundary = GlobalKey();
  bool busy = false;
  List get items => widget.report['items'];
  Future<Uint8List?> render() async {
    // Resolve off-screen photos as well. Broken links collapse just as in the reader.
    await Future.wait([
      precacheImage(const AssetImage(_coverAsset), context),
      precacheImage(const AssetImage(_reportQr), context),
      for (final item in items)
        if (item['photo'] case final String url when url.isNotEmpty)
          precacheImage(_photoProvider(url), context, onError: (_, __) {})
              .timeout(const Duration(seconds: 5), onTimeout: () {}),
    ]);
    if (!mounted) return null;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;
    final box =
        boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
    // Bound texture dimensions and memory even for twelve long articles.
    final ratio = math.min(1080 / box.size.width, 8000 / box.size.height);
    final image = await box.toImage(pixelRatio: ratio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNG encoding failed');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  String? failure;
  Future<void> export(String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final Object? payload =
          action == 'shareReport' ? widget.text : await render();
      if (!mounted ||
          payload == null ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final result =
          await _ReportPageState.device.invokeMethod<String>(action, payload);
      if (!mounted || result == 'cancelled') return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      if (action == 'saveReportImage') {
        messenger.showSnackBar(SnackBar(
            content: Text(result == 'album' ? '已保存到相册 · Bingo' : '已保存到手机')));
      }
    } catch (_) {
      if (mounted) {
        setState(() => failure =
            action == 'saveReportImage' ? '保存失败，请检查手机可用空间后重试' : '分享失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: FractionallySizedBox(
          heightFactor: .88,
          child: Column(children: [
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(children: [
                  const SizedBox(width: 48),
                  const Expanded(
                      child: Text('分享简报',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: _ink,
                              fontSize: 17,
                              fontWeight: FontWeight.bold))),
                  IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded,
                          color: _ink, size: 22))
                ])),
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SingleChildScrollView(
                            child: RepaintBoundary(
                                key: boundary,
                                child: ColoredBox(
                                    color: Colors.white,
                                    child: MediaQuery.withNoTextScaling(
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                          _Cover(widget.report, full: true),
                                          for (var i = 0;
                                              i < items.length;
                                              i++) ...[
                                            if (i > 0)
                                              const Divider(
                                                  height: 1,
                                                  indent: 20,
                                                  endIndent: 16,
                                                  color: _line),
                                            _Article(items[i])
                                          ],
                                          const Divider(
                                              height: 1,
                                              indent: 20,
                                              endIndent: 20,
                                              color: _line),
                                          const SizedBox(height: 16),
                                          Image.asset(_reportQr,
                                              width: 124,
                                              height: 124,
                                              filterQuality:
                                                  FilterQuality.medium,
                                              semanticLabel:
                                                  'Bingo GitHub 仓库二维码'),
                                          const SizedBox(height: 6),
                                          const Text('扫码查看 Bingo 开源项目',
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color: Color(0xff806858))),
                                          const SizedBox(height: 20),
                                        ])))))))),
            if (busy)
              const LinearProgressIndicator(color: _orange, minHeight: 2),
            if (failure != null)
              Text(failure!, style: const TextStyle(color: Colors.red)),
            Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                child: Row(children: [
                  for (final (icon, title, action) in const [
                    (Icons.ios_share_rounded, '分享长图', 'shareReportImage'),
                    (Icons.save_alt_rounded, '保存到手机', 'saveReportImage'),
                    (Icons.text_snippet_outlined, '分享文字', 'shareReport'),
                  ])
                    Expanded(
                        child: TextButton(
                            onPressed: busy ? null : () => export(action),
                            style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 6, horizontal: 2),
                                foregroundColor: _ink),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                      backgroundColor: Colors.white,
                                      radius: 22,
                                      child: Icon(icon,
                                          color: const Color(0xffdf6029),
                                          size: 22)),
                                  const SizedBox(height: 6),
                                  Text(title,
                                      style: const TextStyle(fontSize: 13))
                                ])))
                ]))
          ])));
}
