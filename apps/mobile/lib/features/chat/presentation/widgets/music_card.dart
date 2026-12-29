import 'dart:convert';

import 'package:starry/features/chat/presentation/widgets/music_artwork.dart';

import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MusicCard extends StatelessWidget {
  const MusicCard(this.marker, {super.key});
  final String marker;

  static Future<void> _open(
      BuildContext context, String platform, String id) async {
    try {
      final ok = await const MethodChannel('starry/device_tools')
          .invokeMethod<bool>('openMusic', {'platform': platform, 'id': id});
      if (ok == true) return;
    } on PlatformException {
      // No activity could handle the request.
    } on MissingPluginException {
      // Unsupported host.
    }
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('无法打开歌曲，请检查音乐应用或浏览器')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (marker.trimLeft().startsWith('[音乐]')) {
      final summary = marker.trim().substring(4).trim();
      final split = summary.lastIndexOf('·');
      if (split > 0 && split < summary.length - 1) {
        final name = summary.substring(0, split).trim();
        final artist = summary.substring(split + 1).trim();
        return _card(context, name, artist, null, '复制歌名和歌手', () async {
          await Clipboard.setData(ClipboardData(text: '$name $artist'));
          if (context.mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(content: Text('已复制歌名和歌手，可在音乐应用中搜索')));
          }
        }, copyOnly: true);
      }
    }
    const invalid = Text('歌曲信息不可用');
    if (marker.length < 11) return invalid;
    final dynamic song;
    try {
      final data = marker.substring(8, marker.length - 2);
      song =
          jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(data))));
    } on FormatException {
      return invalid;
    }
    if (song is! Map ||
        song['name'] is! String ||
        song['artist'] is! String ||
        song['id'] is! String ||
        !const ['netease', 'qq'].contains(song['platform'])) {
      return invalid;
    }
    final qq = song['platform'] == 'qq';
    final id = song['id'] as String;
    if (!(qq ? RegExp(r'^[a-zA-Z0-9]{8,24}$') : RegExp(r'^[0-9]{1,20}$'))
        .hasMatch(id)) {
      return invalid;
    }
    final cover = MusicArtwork.validate(song['cover']);
    final platform = song['platform'] as String;
    return _card(context, song['name'], song['artist'], cover,
        qq ? '在 QQ音乐 打开' : '在网易云音乐打开', () => _open(context, platform, id),
        songKey: (platform, id));
  }

  Widget _card(BuildContext context, String name, String artist, Uri? cover,
      String label, VoidCallback action,
      {bool copyOnly = false, (String, String)? songKey}) {
    final c = TodayColors.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return SizedBox(
      width: 300,
      child: Material(
        color: light ? const Color(0xfffffdf9) : c.solidSurface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 13, 10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 64,
                  child: _Artwork(cover, songKey, name),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            fontSize: 15)),
                    const SizedBox(height: 5),
                    Text(artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(
                radius: 16,
                backgroundColor:
                    light ? const Color(0xff234d77) : c.textPrimary,
                child: Icon(
                    copyOnly ? Icons.copy_rounded : Icons.play_arrow_rounded,
                    size: 22,
                    color: light ? Colors.white : c.solidSurface,
                    semanticLabel: label),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork(this.cover, this.songKey, this.name);
  final Uri? cover;
  final (String, String)? songKey;
  final String name;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xffd5e6fc),
      Color(0xffffe6ce),
      Color(0xffe4ddff),
      Color(0xffccece9)
    ];
    final fallback = ExcludeSemantics(
        child: DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
            colors[name.hashCode % colors.length],
            const Color(0xfffff7ed)
          ])),
      child: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset('assets/ink/mini-headphones.png')),
    ));
    Widget image(Uri url, Widget Function() onFailure) {
      return Image(
          image: ResizeImage(AlbumImage(url), width: 192),
          fit: BoxFit.cover,
          frameBuilder: (_, child, frame, __) =>
              frame == null ? fallback : child,
          errorBuilder: (_, __, ___) => onFailure());
    }

    Widget render(Uri url) {
      if (url.host.endsWith('.music.126.net') && !url.hasQuery) {
        return image(url.replace(queryParameters: const {'param': '300y300'}),
            () => image(url, () => fallback));
      }
      return image(url, () => fallback);
    }

    if (cover != null) return render(cover!);
    final key = songKey;
    if (key == null) return fallback;
    return FutureBuilder<Uri?>(
      key: ValueKey(key),
      future: MusicArtwork.lookup(key.$1, key.$2),
      builder: (_, snapshot) =>
          snapshot.data == null ? fallback : render(snapshot.data!),
    );
  }
}
