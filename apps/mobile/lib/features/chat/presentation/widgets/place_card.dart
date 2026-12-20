import 'package:bingo/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:bingo/core/config/app_config.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/chat/presentation/widgets/route_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _orange = Color(0xffdf582c);
const _muted = Color(0xff806f62);
const _ink = Color(0xff34261f);
const _paper = Color(0xfffffdf9);
typedef _Place = Map<String, dynamic>;

class PlaceCard extends StatefulWidget {
  const PlaceCard(
      {required this.id, required this.token, this.fetch, super.key});
  final String id;
  final String? token;
  final Future<Map<String, dynamic>> Function(String)? fetch;
  @override
  State<PlaceCard> createState() => _PlaceCardState();
}

class _PlaceCardState extends State<PlaceCard> {
  late Future<_Place> request;
  Future<_Place> load() {
    final cached = ChatMapCache.get(widget.token, 'place', widget.id);
    if (cached != null) return SynchronousFuture(cached);
    return _fetch();
  }

  Future<_Place> _fetch() async {
    if (widget.fetch != null) return widget.fetch!(widget.id);
    final api = HttpApiGateway(config: AppConfig.fromEnvironment())
      ..accessToken = widget.token;
    try {
      final id = widget.id;
      final token = widget.token;
      final value = await api.fetchPlace(id);
      ChatMapCache.put(token, 'place', id, value);
      return value;
    } finally {
      api.close();
    }
  }

  @override
  void initState() {
    super.initState();
    request = load();
  }

  @override
  void didUpdateWidget(PlaceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != oldWidget.id || widget.token != oldWidget.token) {
      request = load();
    }
  }

  @override
  Widget build(BuildContext context) => Material(
      color: _paper,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xffebdac9)),
          borderRadius: BorderRadius.circular(19)),
      child: SizedBox(
          width: 324,
          child: FutureBuilder<_Place>(
              future: request,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                      height: 143,
                      child: Center(
                          child: Icon(Icons.place_outlined, color: _muted)));
                }
                if (!snapshot.hasData) {
                  return SizedBox(
                      height: 120,
                      child: Center(
                          child: TextButton.icon(
                              onPressed: () => setState(() => request = load()),
                              icon: const Icon(Icons.refresh),
                              label: const Text('重新加载地点'))));
                }
                return _PlaceView(snapshot.requireData);
              })));
}

class _PlaceView extends StatelessWidget {
  const _PlaceView(this.p);
  final _Place p;
  String get distance => p['distance'] < 1000
      ? '${p["distance"]} 米'
      : '${(p["distance"] / 1000).toStringAsFixed(1)} 公里';
  String get origin =>
      p['origin']['source'] == 'device' && p['origin']['name'] != '上次定位'
          ? '你'
          : p['origin']['name'];
  void navigate(BuildContext context) => openMapRoute(
      context, {'origin': p['origin'], 'destination': p, 'mode': 'walking'});
  Future<void> dial(BuildContext context) async {
    try {
      await const MethodChannel('bingo/device_tools')
          .invokeMethod<void>('dialPlace', p['tel']);
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法打开拨号器')));
      }
    }
  }

  Widget photo({int i = 0, int width = 320}) {
    final urls = p['photos'] as List;
    if (i >= urls.length) {
      return const ColoredBox(
          color: Color(0xffffefe2),
          child: Center(
              child: Icon(Icons.storefront_rounded, color: _orange, size: 32)));
    }
    return Image.network(urls[i],
        fit: BoxFit.cover,
        cacheWidth: width,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => photo(i: i + 1, width: width));
  }

  Widget summary({bool full = false}) => Wrap(
          spacing: 6,
          runSpacing: 3,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (p['rating'] != null)
              Text('★ ${p["rating"]}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xffcf521b))),
            if (p['price'] != null)
              Text('人均 ¥${p["price"]}',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xff705f53))),
            Text(full ? '距$origin 直线 $distance' : '距$origin $distance',
                style: const TextStyle(fontSize: 12, color: Color(0xff705f53)))
          ]);
  Widget tags({bool full = false}) {
    final values = (p['tags'] as List).cast<String>();
    return LayoutBuilder(builder: (context, c) {
      final scale = MediaQuery.textScalerOf(context).scale(11);
      var available = c.maxWidth;
      final chips = <Widget>[];
      for (final value in values) {
        final width = value.length * scale + 18;
        if (!full && width > available && chips.isNotEmpty) continue;
        available -= width;
        final first = chips.isEmpty;
        chips.add(Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
                color:
                    first ? const Color(0xffffefdd) : const Color(0xfff6efe7),
                borderRadius: BorderRadius.circular(6)),
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    color: first
                        ? const Color(0xffa45122)
                        : const Color(0xff806653)))));
      }
      return Wrap(spacing: 5, runSpacing: 4, children: chips);
    });
  }

  Widget detailRow(IconData icon, String value) => Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: _muted),
        const SizedBox(width: 9),
        Expanded(
            child: SelectableText(value,
                style: const TextStyle(fontSize: 14, color: _ink)))
      ]));
  void details(BuildContext context) {
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: _paper,
        clipBehavior: Clip.antiAlias,
        builder: (ctx) => SafeArea(
                child: SingleChildScrollView(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                  Stack(children: [
                    SizedBox(
                        width: double.infinity,
                        height: 200,
                        child: photo(width: 1080)),
                    Positioned(
                        right: 12,
                        top: 12,
                        child: IconButton.filled(
                            style: IconButton.styleFrom(
                                backgroundColor: _paper, foregroundColor: _ink),
                            tooltip: '关闭',
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded)))
                  ]),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(19, 16, 19, 22),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p['name'],
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: _ink)),
                            const SizedBox(height: 7),
                            summary(full: true),
                            const SizedBox(height: 8),
                            tags(full: true),
                            if (p['address'] != '')
                              detailRow(
                                  Icons.location_on_outlined, p['address']),
                            if (p['hours'] != '')
                              detailRow(Icons.schedule_rounded, p['hours']),
                            if (p['tel'] != '')
                              detailRow(Icons.phone_outlined, p['tel']),
                            const SizedBox(height: 15),
                            const Text('高德地图 · 地点信息仅供参考',
                                style: TextStyle(fontSize: 11, color: _muted)),
                            const SizedBox(height: 12),
                            Row(children: [
                              if (p['tel'] != '') ...[
                                Expanded(
                                    child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xffffede0),
                                            foregroundColor: _orange),
                                        onPressed: () => dial(ctx),
                                        icon: const Icon(Icons.phone_outlined,
                                            size: 18),
                                        label: const Text('电话'))),
                                const SizedBox(width: 10)
                              ],
                              Expanded(
                                  flex: 2,
                                  child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                          backgroundColor: _orange),
                                      onPressed: () => navigate(ctx),
                                      icon: const Icon(Icons.near_me_outlined,
                                          size: 17),
                                      label: const Text('步行导航')))
                            ])
                          ]))
                ]))));
  }

  @override
  Widget build(BuildContext context) => InkWell(
      onTap: () => details(context),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: LayoutBuilder(builder: (context, c) {
                  final size = (c.maxWidth * .28).clamp(58.0, 82.0);
                  return Row(children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                            width: size, height: size + 4, child: photo())),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(p['name'],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  height: 1.32,
                                  color: _ink)),
                          const SizedBox(height: 5),
                          summary(),
                          const SizedBox(height: 6),
                          tags()
                        ]))
                  ]);
                })),
            const Divider(height: 1, thickness: .7, color: Color(0xffeee1d5)),
            Row(children: [
              const Icon(Icons.location_on_outlined, color: _muted, size: 15),
              const SizedBox(width: 4),
              Expanded(
                  child: Text(p['address'] == '' ? p['name'] : p['address'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 12))),
              InkWell(
                  onTap: () => navigate(context),
                  child: const Padding(
                      padding: EdgeInsets.fromLTRB(9, 11, 0, 11),
                      child: Row(children: [
                        Icon(Icons.near_me_outlined, size: 15, color: _orange),
                        SizedBox(width: 3),
                        Text('导航',
                            style: TextStyle(
                                color: _orange,
                                fontWeight: FontWeight.w600,
                                fontSize: 12))
                      ])))
            ])
          ])));
}
