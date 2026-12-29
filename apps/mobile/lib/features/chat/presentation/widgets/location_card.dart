import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/models/chat_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LocationMap extends StatefulWidget {
  const LocationMap(
      {required this.location,
      this.url,
      this.accessToken,
      this.compact = false,
      super.key});
  final ChatLocation location;
  final String? url;
  final String? accessToken;
  final bool compact;
  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  var _retry = 0;

  String? get _mapUrl {
    final url = widget.url;
    if (!widget.compact || url == null) return url;
    final uri = Uri.parse(url);
    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'height': '480',
    }).toString();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    if (widget.location.hasCoordinates && _mapUrl != null) {
      ChatMapCache.retain(_mapUrl!, widget.accessToken);
    }
    return AspectRatio(
        aspectRatio: widget.compact ? 1 : 480 / 220,
        child: widget.location.hasCoordinates && widget.url != null
            ? Image.network(_mapUrl!,
                key: ValueKey('${widget.url}:$_retry'),
                headers: {
                  if (widget.accessToken != null)
                    'Authorization': 'Bearer ${widget.accessToken}'
                },
                fit: BoxFit.contain,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : ColoredBox(
                        color: c.soft,
                        child: Center(
                            child: SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2)))),
                errorBuilder: (_, error, trace) => Material(
                    color: c.soft,
                    child: InkWell(
                        onTap: () {
                          PaintingBinding.instance.imageCache.evict(
                              NetworkImage(_mapUrl!, headers: {
                            if (widget.accessToken != null)
                              'Authorization': 'Bearer ${widget.accessToken}'
                          }));
                          setState(() => _retry++);
                        },
                        child: Center(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              Icon(Icons.map_outlined, color: c.accent),
                              if (!widget.compact) ...[
                                const SizedBox(height: 8),
                                Text('地图未加载，点击重试',
                                    style: TextStyle(
                                        fontSize: 12, color: c.accent)),
                              ],
                            ])))))
            : ColoredBox(
                color: c.soft,
                child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.location_on_outlined, color: c.accent),
                  if (!widget.compact) ...[
                    const SizedBox(height: 8),
                    Text('仅分享区县，不包含精确位置',
                        style: TextStyle(fontSize: 12, color: c.accent)),
                  ],
                ]))));
  }
}

class LocationCard extends StatelessWidget {
  const LocationCard(
      {required this.location,
      this.mapUrl,
      this.accessToken,
      this.isUser = false,
      super.key});
  final ChatLocation location;
  final String? mapUrl;
  final String? accessToken;
  final bool isUser;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 274),
        child: Material(
            color: isUser ? c.bubbleUser : c.bubbleAgent,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(17),
                    topRight: const Radius.circular(17),
                    bottomLeft: const Radius.circular(17),
                    bottomRight: Radius.circular(isUser ? 4 : 17)),
                side: BorderSide(color: c.cardBorder)),
            child: InkWell(
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => LocationDetailPage(
                        location: location,
                        mapUrl: mapUrl,
                        accessToken: accessToken))),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 8, 8, 8),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(location.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500)),
                                  const SizedBox(height: 4),
                                  Text(location.address,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 11,
                                          height: 1.5,
                                          color: c.textSecondary)),
                                ])),
                            const SizedBox(width: 10),
                            Container(
                                width: 76,
                                height: 76,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: c.cardBorder, width: 2)),
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LocationMap(
                                        location: location,
                                        url: mapUrl,
                                        accessToken: accessToken,
                                        compact: true))),
                          ]),
                          const SizedBox(height: 7),
                          Divider(height: 1, color: c.divider),
                          Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 2),
                              child: Row(children: [
                                Icon(Icons.location_on_outlined,
                                    size: 12, color: c.textSecondary),
                                const SizedBox(width: 5),
                                Text(isUser ? '我分享的位置' : '位置',
                                    style: TextStyle(
                                        fontSize: 10, color: c.textSecondary)),
                              ])),
                        ])))));
  }
}

class LocationDetailPage extends StatelessWidget {
  const LocationDetailPage(
      {required this.location, this.mapUrl, this.accessToken, super.key});
  final ChatLocation location;
  final String? mapUrl;
  final String? accessToken;
  Future<void> _openMap(BuildContext context) async {
    try {
      await const MethodChannel('starry/device_tools')
          .invokeMethod<void>('openLocationMap', {
        'longitude': location.longitude,
        'latitude': location.latitude,
        'name': location.name
      });
    } on PlatformException {
      if (context.mounted) showCenterToast(context, '没有可打开的地图应用，请复制地址');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Theme(
        data: buildMintTheme(context),
        child: ApricotScaffold(
            appBar: AppBar(title: const Text('位置详情'), centerTitle: true),
            body: ListView(padding: const EdgeInsets.all(22), children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(21),
                  child: LocationMap(
                      location: location,
                      url: mapUrl,
                      accessToken: accessToken)),
              const SizedBox(height: 20),
              Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                      color: c.cardPrimary,
                      borderRadius: BorderRadius.circular(24)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(location.name,
                            style: TextStyle(
                                fontSize: 23, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        Text(location.address,
                            style:
                                TextStyle(color: c.textSecondary, height: 1.8)),
                        const SizedBox(height: 8),
                        Text(
                            location.source == 'current'
                                ? '用户发送的当时位置，不是实时位置'
                                : '用户选择的地点，不代表当前所在位置',
                            style: TextStyle(
                                fontSize: 12, color: c.textSecondary)),
                        if (location.precision == 'approximate')
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('此位置为大致定位，仅供参考',
                                  style: TextStyle(
                                      fontSize: 12, color: c.textSecondary))),
                        const SizedBox(height: 20),
                        Wrap(spacing: 10, runSpacing: 10, children: [
                          if (location.hasCoordinates)
                            OutlinedButton.icon(
                                onPressed: () => _openMap(context),
                                icon: const Icon(Icons.map_outlined),
                                label: const Text('打开地图')),
                          OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(
                                    text:
                                        '${location.name}\n${location.address}'));
                                if (context.mounted) {
                                  showCenterToast(context, '地址已复制');
                                }
                              },
                              icon: const Icon(Icons.copy_outlined),
                              label: const Text('复制地址')),
                        ]),
                      ])),
            ])));
  }
}
