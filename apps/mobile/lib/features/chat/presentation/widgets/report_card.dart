import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:starry/core/config/app_config.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/data/report_reader.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: (MediaQuery.sizeOf(context).width * .79).clamp(0, 420)),
        child: Material(
            color: c.bubbleAgent,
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
                    return SizedBox(
                        height: 110, child: ColoredBox(color: c.soft));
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
                            _Cover(report),
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Column(children: [
                                  const SizedBox(height: 6),
                                  for (final (index, item)
                                      in (report['items'] as List)
                                          .take(3)
                                          .indexed)
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              _Number(index),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                  child: Text(item['title'],
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                          color: c.textPrimary,
                                                          fontSize: 14,
                                                          height: 1.45,
                                                          fontWeight:
                                                              FontWeight.w500)))
                                            ])),
                                  const SizedBox(height: 6),
                                  Divider(height: 1, color: c.divider),
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      child: Row(children: [
                                        Expanded(
                                            child: Text(
                                                '共 ${(report["items"] as List).length} 条资讯，查看全部',
                                                style: TextStyle(
                                                    color: c.textPrimary,
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600))),
                                        Icon(Icons.chevron_right_rounded,
                                            size: 20, color: c.accent)
                                      ]))
                                ]))
                          ]));
                })));
  }
}

class _Cover extends StatelessWidget {
  const _Cover(this.report, {this.full = false});
  final ReportData report;
  final bool full;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final date = DateTime.parse(report['date']);
    final items = report['items'] as List;
    final minutes =
        (items.fold<int>(0, (sum, i) => sum + (i['body'] as String).length) /
                260)
            .ceil()
            .clamp(2, 99);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
        borderRadius: BorderRadius.circular(full ? 22 : 0),
        child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? [c.solidSurface, const Color(0xff304468)]
                        : const [
                            Color(0xfffff9eb),
                            Color(0xffffeed9),
                            Color(0xffd9eafd)
                          ])),
            child: SizedBox(
                width: double.infinity,
                child: Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _Hills(dark))),
                  Positioned(
                      right: 9,
                      bottom: full ? 40 : 30,
                      child: Image.asset('assets/ink/sketch-send.webp',
                          width: full ? 74 : 52, excludeFromSemantics: true)),
                  Padding(
                      padding: EdgeInsets.fromLTRB(full ? 20 : 15,
                          full ? 20 : 14, full ? 92 : 65, full ? 42 : 30),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${date.month}月${date.day}日  ·  星期${'一二三四五六日'[date.weekday - 1]}',
                                style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: full ? 14 : 12,
                                    fontWeight: FontWeight.w500)),
                            const SizedBox(height: 5),
                            Text(report['title'],
                                maxLines: full ? null : 2,
                                overflow: full ? null : TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: full ? 27 : 21,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700)),
                            if (full) ...[
                              const SizedBox(height: 8),
                              Text('${items.length} 条资讯  ·  约 $minutes 分钟读完',
                                  style: TextStyle(
                                      color: c.textSecondary, fontSize: 13)),
                            ]
                          ])),
                ]))));
  }
}

class _Hills extends CustomPainter {
  const _Hills(this.dark);
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.translate(0, h);
    final paint = Paint();
    void hill(Color color, double scale, double offset) {
      final path = Path()..moveTo(0, 0);
      for (int i = 0; i <= 100; i++) {
        final x = i / 100;
        final y = scale *
            (.46 +
                .18 * math.sin(11 * x + offset) +
                .55 * x * x +
                .012 * math.sin(i * 2));
        path.lineTo(w * x, -y);
      }
      path.lineTo(w, 0);
      canvas.drawPath(path, paint..color = color);
    }

    hill(dark ? const Color(0xff48557a) : const Color(0xffc2d6ed), 35, 3);
    hill(dark ? const Color(0xff354664) : const Color(0xff97b7dc), 24, 0);
    hill(dark ? const Color(0xff263a59) : const Color(0xff779ac6), 14, 2);
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) => dark != oldDelegate.dark;
}

class _Number extends StatelessWidget {
  const _Number(this.index);
  final int index;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
            color: dark ? const Color(0xff374966) : const Color(0xffe3efff),
            borderRadius: BorderRadius.circular(8)),
        child: Text((index + 1).toString().padLeft(2, '0'),
            style: TextStyle(
                color: TodayColors.of(context).accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.45,
                fontFeatures: const [ui.FontFeature.tabularFigures()])));
  }
}

class _ReportIcon extends CustomPainter {
  const _ReportIcon({required this.color});
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    final path = Path();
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
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_ReportIcon old) => old.color != color;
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

class _ReportPageState extends State<ReportPage> with WidgetsBindingObserver {
  static const device = MethodChannel('starry/device_tools');

  late final api = HttpApiGateway(config: AppConfig.fromEnvironment())
    ..accessToken = widget.token;

  ReportData get report => widget.report;
  List get items => report['items'];
  late final ReportReader reader;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final progress =
        ChatMapCache.get(widget.token, 'report-progress', widget.id) ??
            <String, dynamic>{};
    ChatMapCache.put(widget.token, 'report-progress', widget.id, progress);
    reader = ReportReader(
        () => api.reportSpeech(widget.id), api.stopGroupSpeech, progress);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) reader.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reader.dispose();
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
    reader.pause();
    try {
      await device.invokeMethod<void>(action, value);
    } on Exception {
      error('暂时无法打开，请稍后再试');
    }
  }

  Widget _controls(TodayColors c, String kind) => ListenableBuilder(
      listenable: reader,
      builder: (context, _) {
        final time = reader.elapsed;
        final label = reader.playing
            ? '暂停朗读'
            : reader.paused
                ? '继续朗读'
                : '听${report["name"]}读$kind';
        return SafeArea(
            top: false,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Material(
                    color: Theme.of(context).brightness == Brightness.light
                        ? const Color(0xffffefc3)
                        : c.solidSurface,
                    shape: StadiumBorder(
                        side:
                            BorderSide(color: c.accent.withValues(alpha: .6))),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                        onTap: () {
                          if (reader.playing) {
                            reader.pause();
                          } else {
                            reader.play();
                          }
                        },
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            child: Row(children: [
                              CircleAvatar(
                                  radius: 18,
                                  backgroundColor: c.accent,
                                  child: Icon(
                                      reader.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: c.solidSurface)),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(label,
                                        style: TextStyle(
                                            color: c.textPrimary,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600)),
                                    if (reader.reason != null)
                                      Text(reader.reason!,
                                          style: TextStyle(
                                              color: c.textSecondary,
                                              fontSize: 12))
                                  ])),
                              if (reader.playing || reader.paused)
                                Text(
                                    '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, "0")}',
                                    style: TextStyle(
                                        color: c.textSecondary,
                                        fontFeatures: const [
                                          ui.FontFeature.tabularFigures()
                                        ]))
                              else
                                Image.asset('assets/ink/mini-headphones.png',
                                    width: 32, excludeFromSemantics: true)
                            ]))))));
      });

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final kind = _kind(report['title']);
    return PopScope<void>(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) reader.pause();
        },
        child: TodayBackdrop(
            child: Scaffold(
                bottomNavigationBar: _controls(c, kind),
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                    backgroundColor: Colors.transparent,
                    scrolledUnderElevation: 0,
                    systemOverlayStyle: c.systemOverlayStyle,
                    foregroundColor: c.textPrimary,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    toolbarHeight: 54,
                    centerTitle: true,
                    title: Text(kind,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary)),
                    leading: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            size: 21),
                        onPressed: () => Navigator.maybePop(context)),
                    actions: [
                      IconButton(
                          tooltip: '分享',
                          onPressed: () {
                            reader.pause();
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              backgroundColor: c.paper,
                              clipBehavior: Clip.antiAlias,
                              builder: (_) => _ReportExport(report: report),
                            );
                          },
                          icon: CustomPaint(
                              size: const Size.square(22),
                              painter: _ReportIcon(color: c.textPrimary))),
                      const SizedBox(width: 4)
                    ]),
                body: SafeArea(
                    top: false,
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        children: [
                          _Cover(report, full: true),
                          for (int i = 0; i < items.length; i++)
                            Container(
                                margin: const EdgeInsets.only(top: 12),
                                decoration: BoxDecoration(
                                    color: c.cardPrimary,
                                    border: Border.all(color: c.cardBorder),
                                    borderRadius: BorderRadius.circular(20)),
                                child: _Article(items[i], i,
                                    onOpen: (url) =>
                                        launch('openReportSource', url))),
                          const SizedBox(height: 32)
                        ])))));
  }
}

class _Article extends StatelessWidget {
  const _Article(this.item, this.index, {this.onOpen});
  final int index;
  final ReportData item;
  final ValueChanged<String>? onOpen;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
                padding: const EdgeInsets.only(top: 2), child: _Number(index)),
            const SizedBox(width: 10),
            Expanded(
                child: Text(item['title'],
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: c.textPrimary)))
          ]),
          const SizedBox(height: 7),
          Text(item['body'],
              style:
                  TextStyle(fontSize: 15, height: 1.75, color: c.textPrimary)),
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
                      style: TextStyle(color: c.textSecondary, fontSize: 13)))
            else
              InkWell(
                  onTap: () => onOpen!(source),
                  child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 3),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('查看来源 ',
                            style: TextStyle(color: c.accent, fontSize: 13)),
                        Icon(Icons.north_east_rounded,
                            color: c.accent, size: 15)
                      ])))
        ]));
  }
}

ImageProvider _photoProvider(String url) =>
    ResizeImage(NetworkImage(url), width: 1000);

class _ReportExport extends StatefulWidget {
  const _ReportExport({required this.report});
  final ReportData report;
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
      final payload = await render();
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
            content: Text(result == 'album' ? '已保存到相册 · 星语' : '已保存到手机')));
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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return SafeArea(
        top: false,
        child: FractionallySizedBox(
            heightFactor: .88,
            child: Column(children: [
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(children: [
                    const SizedBox(width: 48),
                    Expanded(
                        child: Text('分享到',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.bold))),
                    IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Icons.close_rounded,
                            color: c.textPrimary, size: 22))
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
                                      color: c.solidSurface,
                                      child: MediaQuery.withNoTextScaling(
                                          child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                            _Cover(widget.report, full: true),
                                            for (var i = 0;
                                                i < items.length;
                                                i++) ...[
                                              if (i > 0)
                                                Divider(
                                                    height: 1,
                                                    indent: 20,
                                                    endIndent: 16,
                                                    color: c.divider),
                                              _Article(items[i], i)
                                            ],
                                          ])))))))),
              if (busy) LinearProgressIndicator(color: c.accent, minHeight: 2),
              if (failure != null)
                Text(failure!, style: TextStyle(color: c.danger)),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 16),
                child: LayoutBuilder(builder: (context, constraints) {
                  final width = math.max(
                      constraints.maxWidth / 5,
                      math.max(70.0,
                          MediaQuery.textScalerOf(context).scale(14) * 4 + 10));
                  return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final (title, action) in const [
                          ('微信', 'reportWeChat'),
                          ('朋友圈', 'reportMoments'),
                          ('小红书', 'reportXhs'),
                          ('保存图片', 'saveReportImage'),
                          ('更多', 'shareReportImage'),
                        ])
                          SizedBox(
                              width: width,
                              child: IconFeedback(
                                         size: const Size.square(52), top: 4,
                                  onTap: busy ? null : () => export(action),
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _ShareBadge(action),
                                            const SizedBox(height: 9),
                                            Text(title,
                                                style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w400,
                                                    color: c.textPrimary)),
                                          ]))))
                      ]));
                }),
              )
            ])));
  }
}

class _ShareBadge extends StatelessWidget {
  const _ShareBadge(this.action);
  final String action;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ExcludeSemantics(
        child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (action) {
                  'reportWeChat' || 'reportMoments' => const Color(0xff16c766),
                  'reportXhs' => const Color(0xffff2442),
                  _ => Theme.of(context).brightness == Brightness.light
                      ? Colors.white
                      : c.cardPrimary,
                }),
            child: switch (action) {
              'reportWeChat' || 'reportMoments' => CustomPaint(
                  size: const Size.square(34),
                  painter: _SocialMark(action == 'reportMoments')),
              'reportXhs' => const Text('小红书',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      fontSize: 14,
                      letterSpacing: -.6,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              'saveReportImage' => CustomPaint(
                  size: const Size.square(30),
                  painter: _SavePictureMark(c.textPrimary)),
              _ =>
                Icon(Icons.more_horiz_rounded, color: c.textPrimary, size: 29)
            }));
  }
}

class _SavePictureMark extends CustomPainter {
  const _SavePictureMark(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final frame = Path()
      ..moveTo(14, 25)
      ..lineTo(7, 25)
      ..quadraticBezierTo(3, 25, 3, 21)
      ..lineTo(3, 8)
      ..quadraticBezierTo(3, 4, 7, 4)
      ..lineTo(21, 4)
      ..quadraticBezierTo(25, 4, 25, 8)
      ..lineTo(25, 13);
    final hills = Path()
      ..moveTo(3, 20)
      ..lineTo(9, 14)
      ..quadraticBezierTo(10.5, 12.5, 12, 14)
      ..lineTo(14, 16)
      ..lineTo(17.5, 12.5)
      ..quadraticBezierTo(19, 11, 20.5, 12.5)
      ..lineTo(22, 14);
    canvas.drawPath(frame, ink);
    canvas.drawPath(hills, ink);
    canvas.drawCircle(
        const Offset(9, 9), 1.85, Paint()..color = const Color(0xffefa122));
    canvas.drawPath(
        Path()
          ..moveTo(22, 17)
          ..lineTo(22, 27)
          ..moveTo(17.5, 22.5)
          ..lineTo(22, 27)
          ..lineTo(26.5, 22.5),
        ink);
  }

  @override
  bool shouldRepaint(_SavePictureMark oldDelegate) =>
      color != oldDelegate.color;
}

class _SocialMark extends CustomPainter {
  const _SocialMark(this.moments);
  final bool moments;
  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()
      ..color = Colors.white
      ..isAntiAlias = true;
    if (moments) {
      canvas.translate(17, 17);
      white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(Offset.zero, 14.5, white);
      for (int i = 0; i < 8; i++) {
        canvas.drawLine(
            const Offset(-12.98, -6.45), const Offset(2.67, -6.45), white);
        canvas.rotate(math.pi / 4);
      }
      return;
    }
    void bubble(double x, double y, double r, bool right) {
      final side = right ? 1 : -1;
      final oval =
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 1.65);
      final tail = Path()
        ..moveTo(x + side * r * .5, y + r * .5)
        ..lineTo(x + side * r * .66, y + r * .97)
        ..lineTo(x + side * r * .1, y + r * .65)
        ..close();
      final green = Paint()..color = const Color(0xff16c766);
      if (right) canvas.drawOval(oval.inflate(1.1), green);
      canvas.drawOval(oval, white);
      canvas.drawPath(tail, white);
      for (final dx in [-.35, .35]) {
        canvas.drawCircle(Offset(x + r * dx, y - r * .18), r * .115, green);
      }
    }

    bubble(12.5, 13, 11.4, false);
    bubble(23.5, 21, 9.5, true);
  }

  @override
  bool shouldRepaint(_SocialMark oldDelegate) => oldDelegate.moments != moments;
}
