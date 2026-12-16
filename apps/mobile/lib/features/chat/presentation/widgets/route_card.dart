import 'package:bingo/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:bingo/core/config/app_config.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _orange = Color(0xffec592c);
const _ink = Color(0xff35251e);
const _modes = {
  'driving': ('驾车', 'car'),
  'transit': ('公交', 'bus'),
  'cycling': ('骑行', 'ride'),
  'walking': ('步行', 'walk')
};
typedef _Data = Map<String, dynamic>;

Future<void> openMapRoute(
    BuildContext context, Map<String, dynamic> route) async {
  String place(Map p) =>
      "${p['location']},${p['name'].toString().replaceAll(',', '，')}";
  final url = Uri.https('uri.amap.com', '/navigation', {
    if (route['origin']['source'] != 'device') 'from': place(route['origin']),
    'to': place(route['destination']),
    'mode': _modes[route['mode']]!.$2,
    'coordinate': 'gaode',
    'src': 'Bingo',
  });
  try {
    await const MethodChannel('bingo/device_tools')
        .invokeMethod<void>('openRoute', url.toString());
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('未找到可用的地图应用或浏览器')));
    }
  }
}

class RouteCard extends StatefulWidget {
  const RouteCard(
      {required this.id, required this.token, this.fetch, super.key});
  final Future<Map<String, dynamic>> Function(String,
      {String? mode, required bool refresh})? fetch;
  final String id;
  final String? token;
  @override
  State<RouteCard> createState() => _RouteCardState();
}

class _RouteCardState extends State<RouteCard> {
  final api = HttpApiGateway(config: AppConfig.fromEnvironment());
  final cache = <String, _Data>{};
  _Data? data;
  String? error;
  bool busy = false;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(RouteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token || oldWidget.id != widget.id) {
      data = null;
      cache.clear();
      load();
    }
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  void notice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> load({String? mode, bool refresh = false}) async {
    final seq = ++request;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      api.accessToken = widget.token;
      final result = (!refresh
              ? cache[mode] ??
                  ChatMapCache.get(widget.token, 'route', widget.id, mode)
              : null) ??
          await (widget.fetch ?? api.fetchRoute)(widget.id,
              mode: mode, refresh: refresh);
      if (!mounted || seq != request) return;
      cache[result['mode']] = result;
      ChatMapCache.put(
          widget.token, 'route', widget.id, result, result['mode']);
      ChatMapCache.put(widget.token, 'route', widget.id, result);
      data = result;
    } catch (e) {
      if (!mounted || seq != request) return;
      error = e is ApiException ? e.message : '暂时无法读取路线';
      if (data != null) notice(error!);
    } finally {
      if (mounted && seq == request) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  void details(_Data route) {
    final steps = route['steps'] as List;
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: const Color(0xfffffcf9),
        builder: (ctx) => SafeArea(
            child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * .7,
                child: Column(children: [
                  ListTile(
                      title: const Text('路线详情',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                          "${route['origin']['address']} → ${route['destination']['address']}"),
                      trailing: IconButton(
                          tooltip: '重新规划',
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () {
                            Navigator.pop(ctx);
                            load(mode: route['mode'], refresh: true);
                          })),
                  Expanded(
                      child: ListView.builder(
                          itemCount: steps.length,
                          itemBuilder: (_, i) => ListTile(
                              leading: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: const Color(0xffffeee2),
                                  child: Text('${i + 1}',
                                      style: const TextStyle(
                                          color: _orange, fontSize: 12))),
                              title: Text(steps[i],
                                  style: const TextStyle(fontSize: 15))))),
                ]))));
  }

  @override
  Widget build(BuildContext context) {
    final route = data;
    return Container(
        width: 314,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: const Color(0xfffffcf9),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xffefddcc)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x093c240d),
                  blurRadius: 16,
                  offset: Offset(0, 5))
            ]),
        child: route == null
            ? SizedBox(
                height: 112,
                child: Center(
                    child: busy
                        ? const CircularProgressIndicator.adaptive()
                        : TextButton(
                            onPressed: () => load(),
                            child: Text('$error · 重试'))))
            : RouteBody(
                route: route,
                token: widget.token,
                busy: busy,
                onMode: (m) => load(mode: m),
                onDetails: () => details(route),
                onNavigate: () => openMapRoute(context, route)));
  }
}

class RouteBody extends StatelessWidget {
  const RouteBody(
      {required this.route,
      required this.token,
      required this.busy,
      required this.onMode,
      required this.onDetails,
      required this.onNavigate,
      super.key});
  final Map<String, dynamic> route;
  final String? token;
  final bool busy;
  final ValueChanged<String> onMode;
  final VoidCallback onDetails, onNavigate;
  @override
  Widget build(BuildContext context) {
    final mins = ((route['duration'] as num) / 60).ceil().clamp(1, 999999);
    final time = [
      if (mins >= 60) '${mins ~/ 60}小时',
      if (mins % 60 > 0) '${mins % 60}分'
    ].join();
    String number(num value) =>
        value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    final distance = route['distance'] as num;
    final fee = route['tolls'] as num?;
    final map = _RouteMap(data: route['map'], token: token);
    Widget name(String key) => Flexible(
        child: Text(route[key]['name'],
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 16, color: _ink)));
    Widget action(String text, VoidCallback tap, bool main) => Expanded(
        child: Material(
            color: main ? _orange : const Color(0xffffefe3),
            borderRadius: BorderRadius.circular(13),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: busy ? null : tap,
                child: Container(
                    alignment: Alignment.center,
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: main
                        ? const BoxDecoration(
                            gradient: LinearGradient(
                                colors: [Color(0xfffa813d), _orange]))
                        : null,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(children: [
                          if (main)
                            const Padding(
                                padding: EdgeInsets.only(right: 5),
                                child: Icon(Icons.near_me_outlined,
                                    color: Colors.white, size: 16)),
                          Text(text,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: main ? Colors.white : _orange))
                        ]))))));
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 3, 4, 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                name('origin'),
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.arrow_forward_rounded,
                        size: 18, color: _orange)),
                name('destination')
              ])),
          ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Stack(children: [
                map,
                Positioned(
                    right: 6,
                    bottom: 6,
                    child: IconButton.filled(
                        tooltip: '放大地图',
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _ink,
                            minimumSize: const Size.square(32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        icon: const Icon(Icons.fullscreen_rounded, size: 18),
                        onPressed: () => showDialog<void>(
                            context: context,
                            builder: (ctx) => Dialog.fullscreen(
                                backgroundColor: Colors.black,
                                child: Stack(children: [
                                  Positioned.fill(
                                      child: InteractiveViewer(
                                          maxScale: 6,
                                          child: Center(child: map))),
                                  const SafeArea(
                                      child: CloseButton(color: Colors.white))
                                ])))))
              ])),
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 9, 4, 4),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                            color: const Color(0xfff7f0e9),
                            borderRadius: BorderRadius.circular(11)),
                        child: Row(children: [
                          for (final mode in _modes.keys)
                            Expanded(
                                child: Semantics(
                                    selected: route['mode'] == mode,
                                    button: true,
                                    child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: busy || route['mode'] == mode
                                            ? null
                                            : () => onMode(mode),
                                        child: Container(
                                            height: 31,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                                color: route['mode'] == mode
                                                    ? Colors.white
                                                    : null),
                                            child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(_modes[mode]!.$1,
                                                    style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: route['mode'] ==
                                                                mode
                                                            ? FontWeight.w600
                                                            : FontWeight.w400,
                                                        color: route['mode'] == mode
                                                            ? _orange
                                                            : const Color(0xff806f63))))))))
                        ])),
                    const SizedBox(height: 5),
                    SizedBox(
                        height: 2,
                        child: busy
                            ? const LinearProgressIndicator(color: _orange)
                            : null),
                    const SizedBox(height: 4),
                    Text('预计 $time',
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                        [
                          distance < 1000
                              ? '$distance 米'
                              : '${number(distance / 1000)} 公里',
                          if (fee != null)
                            fee == 0 ? '无过路费' : '过路费约 ${number(fee)} 元'
                        ].join(' · '),
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xff846f60))),
                    const SizedBox(height: 13),
                    Row(children: [
                      action('路线详情', onDetails, false),
                      const SizedBox(width: 9),
                      action('导航', onNavigate, true)
                    ])
                  ]))
        ]);
  }
}

class _RouteMap extends StatefulWidget {
  const _RouteMap({required this.data, required this.token});
  final _Data data;
  final String? token;
  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> {
  int retry = 0;
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final uri = AppConfig.fromEnvironment()
        .endpoint('/locations/map')
        .replace(queryParameters: {
      for (final key in ['longitude', 'latitude', 'zoom'])
        key: data[key].toString(),
      'height': '282',
      'marker': 'false'
    });
    ChatMapCache.retain(uri.toString(), widget.token);
    return AspectRatio(
        aspectRatio: 480 / 282,
        child: ColoredBox(
            color: const Color(0xfff6f0e8),
            child: Image.network(uri.toString(),
                key: ValueKey('$uri-$retry'),
                headers: {
                  if (widget.token != null)
                    'Authorization': 'Bearer ${widget.token}'
                },
                fit: BoxFit.fill,
                frameBuilder: (_, child, frame, __) => frame == null
                    ? const Center(
                        child: Icon(Icons.map_outlined, color: Colors.brown))
                    : CustomPaint(
                        foregroundPainter: _LinePainter(data,
                            DefaultTextStyle.of(context).style.fontFamily),
                        child: child),
                errorBuilder: (_, __, ___) => Center(
                    child: TextButton.icon(
                        onPressed: () => setState(() => retry++),
                        icon: const Icon(Icons.refresh),
                        label: const Text('重新加载地图'))))));
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.data, this.fontFamily);
  final String? fontFamily;
  final _Data data;
  @override
  void paint(Canvas canvas, Size size) {
    Offset xy(List p) => Offset(size.width * p[0], size.height * p[1]);
    final paths = <Path>[];
    for (final line in data['lines']) {
      final points = (line['points'] as List).map((p) => xy(p)).toList();
      final path = Path()..addPolygon(points, false);
      if (line['dashed'] == true) {
        for (final metric in path.computeMetrics()) {
          for (double i = 0; i < metric.length; i += 11) {
            paths.add(metric.extractPath(i, i + 5));
          }
        }
      } else {
        paths.add(path);
      }
    }
    for (final outline in [true, false]) {
      final paint = Paint()
        ..color = outline ? Colors.white : const Color(0xff07b770)
        ..strokeWidth = outline ? 7 : 4.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final path in paths) {
        canvas.drawPath(path, paint);
      }
    }
    for (int i = 0; i < 2; i++) {
      final p = xy(data['pins'][i]);
      final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: 22, height: 22),
          const Radius.circular(8));
      canvas.drawRRect(box.inflate(2), Paint()..color = Colors.white);
      canvas.drawRRect(
          box,
          Paint()
            ..color =
                i == 0 ? const Color(0xff07b770) : const Color(0xffff514c));
      final text = TextPainter(
          text: TextSpan(
              text: i == 0 ? '起' : '终',
              style: TextStyle(
                  fontFamily: fontFamily,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 12)),
          textDirection: TextDirection.ltr)
        ..layout();
      text.paint(canvas, p - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      oldDelegate.data != data || fontFamily != oldDelegate.fontFamily;
}
