import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:starry/core/config/app_config.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/presentation/widgets/route_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Material(
        color: c.bubbleAgent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: c.cardBorder),
            borderRadius: BorderRadius.circular(19)),
        child: SizedBox(
            width: 324,
            child: FutureBuilder<_Place>(
                future: request,
                builder: (_, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return SizedBox(
                        height: 143,
                        child: Center(
                            child: Icon(Icons.place_outlined,
                                color: c.textSecondary)));
                  }
                  if (!snapshot.hasData) {
                    return SizedBox(
                        height: 120,
                        child: Center(
                            child: TextButton.icon(
                                onPressed: () =>
                                    setState(() => request = load()),
                                icon: const Icon(Icons.refresh),
                                label: const Text('重新加载地点'))));
                  }
                  return _PlaceView(snapshot.requireData, c);
                })));
  }
}

class _PlaceView extends StatelessWidget {
  const _PlaceView(this.p, this.c);
  final TodayColors c;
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
      await const MethodChannel('starry/device_tools')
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
      return ColoredBox(
          color: c.soft,
          child: Center(
              child:
                  Icon(Icons.storefront_rounded, color: c.accent, size: 32)));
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
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.accent)),
            if (p['price'] != null)
              Text('人均 ¥${p["price"]}',
                  style: TextStyle(fontSize: 12, color: c.textSecondary)),
            Text(full ? '距$origin 直线 $distance' : '距$origin $distance',
                style: TextStyle(fontSize: 12, color: c.textSecondary))
          ]);
  Widget tags({bool full = false}) {
    final values = (p['tags'] as List).cast<String>();
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(11);
      var available = constraints.maxWidth;
      final chips = <Widget>[];
      for (final value in values) {
        final width = value.length * scale + 18;
        if (!full && width > available && chips.isNotEmpty) continue;
        available -= width;
        final first = chips.isEmpty;
        chips.add(Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
                color: first ? c.accent.withValues(alpha: .12) : c.soft,
                borderRadius: BorderRadius.circular(6)),
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11, color: first ? c.accent : c.textSecondary))));
      }
      return Wrap(spacing: 5, runSpacing: 4, children: chips);
    });
  }

  Widget detailRow(IconData icon, String value) => Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: c.textSecondary),
        const SizedBox(width: 9),
        Expanded(
            child: SelectableText(value,
                style: TextStyle(fontSize: 14, color: c.textPrimary)))
      ]));
  void details(BuildContext context) {
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: c.solidSurface,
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
                                backgroundColor: c.solidSurface,
                                foregroundColor: c.textPrimary),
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
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary)),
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
                            Text('高德地图 · 地点信息仅供参考',
                                style: TextStyle(
                                    fontSize: 11, color: c.textSecondary)),
                            const SizedBox(height: 12),
                            Row(children: [
                              if (p['tel'] != '') ...[
                                Expanded(
                                    child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                            backgroundColor: c.buttonBg,
                                            foregroundColor: c.accent),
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
                                          backgroundColor: c.primaryBg,
                                          foregroundColor: c.primaryFg),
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
                child: LayoutBuilder(builder: (context, constraints) {
                  final size = (constraints.maxWidth * .28).clamp(58.0, 82.0);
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
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  height: 1.32,
                                  color: c.textPrimary)),
                          const SizedBox(height: 5),
                          summary(),
                          const SizedBox(height: 6),
                          tags()
                        ]))
                  ]);
                })),
            Divider(height: 1, thickness: .7, color: c.divider),
            Row(children: [
              Icon(Icons.location_on_outlined,
                  color: c.textSecondary, size: 15),
              const SizedBox(width: 4),
              Expanded(
                  child: Text(p['address'] == '' ? p['name'] : p['address'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 12))),
              InkWell(
                  onTap: () => navigate(context),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 11, 0, 11),
                      child: Row(children: [
                        Icon(Icons.near_me_outlined, size: 15, color: c.accent),
                        const SizedBox(width: 3),
                        Text('导航',
                            style: TextStyle(
                                color: c.accent,
                                fontWeight: FontWeight.w600,
                                fontSize: 12))
                      ])))
            ])
          ])));
}
