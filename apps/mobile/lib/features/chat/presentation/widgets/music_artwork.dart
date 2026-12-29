import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

// NetworkImage appends headers to Dart's default User-Agent. The album CDN
// rejects the resulting pair, so set a single value on the request instead.
class AlbumImage extends ImageProvider<AlbumImage> {
  const AlbumImage(this.url);
  final Uri url;

  @override
  Future<AlbumImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  bool operator ==(Object other) => other is AlbumImage && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  ImageStreamCompleter loadImage(AlbumImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: key._load(decode), scale: 1);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final client = HttpClient();
    Future<Uint8List> fetch() async {
      final req = await client.getUrl(url);
      req.headers.set(HttpHeaders.userAgentHeader, 'Starry/1.0 (Android)');
      req.headers.set(
          'Referer',
          url.host.endsWith('.music.126.net')
              ? 'https://music.163.com/'
              : 'https://y.qq.com/');
      final response = await req.close();
      if (response.statusCode != 200) {
        throw NetworkImageLoadException(
            statusCode: response.statusCode, uri: url);
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 5 * 1024 * 1024) {
          throw const FormatException('Album artwork too large');
        }
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    }

    try {
      final bytes = await fetch().timeout(const Duration(seconds: 8));
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } finally {
      client.close(force: true);
    }
  }
}

/// Only song identifiers are needed to repair older cards without artwork.
class MusicArtwork {
  static final _cache = <String, (DateTime, Future<Uri?>)>{};

  static Uri? validate(Object? raw) {
    if (raw is! String || raw.length > 1024) return null;
    final url = Uri.tryParse(raw);
    if (url == null ||
        !['http', 'https'].contains(url.scheme) ||
        url.userInfo.isNotEmpty ||
        url.hasPort ||
        !['.music.126.net', '.gtimg.cn', '.qq.com'].any(url.host.endsWith)) {
      return null;
    }
    return url.replace(scheme: 'https');
  }

  static Future<Uri?> lookup(String platform, String id) {
    final key = '$platform/$id';
    final now = DateTime.now();
    final entry = _cache[key];
    if (entry != null && now.isBefore(entry.$1)) return entry.$2;
    if (_cache.length >= 128) _cache.remove(_cache.keys.first);
    final result = _fetch(platform, id);
    _cache[key] = (now.add(const Duration(minutes: 2)), result);
    return result;
  }

  static Future<Uri?> _fetch(String platform, String id) async {
    final qq = platform == 'qq';
    final uri = qq
        ? Uri.https('u.y.qq.com', '/cgi-bin/musicu.fcg', {
            'data': jsonEncode({
              'song': {
                'module': 'music.pf_song_detail_svr',
                'method': 'get_song_detail_yqq',
                'param': {'song_mid': id}
              }
            })
          })
        : Uri.https('music.163.com', '/api/song/detail', {'ids': '[$id]'});
    final client = HttpClient()..userAgent = 'Mozilla/5.0';
    Future<Uri?> request() async {
      final req = await client.getUrl(uri);
      req.followRedirects = false;
      req.headers
          .set('Referer', qq ? 'https://y.qq.com/' : 'https://music.163.com/');
      final response = await req.close();
      if (response.statusCode != 200) return null;
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 256 * 1024) return null;
        bytes.addAll(chunk);
      }
      return parse(jsonDecode(utf8.decode(bytes)), platform, id);
    }

    try {
      return await request().timeout(const Duration(seconds: 4));
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Uri? parse(Object? data, String platform, String id) {
    if (platform == 'qq') {
      if (data
          case {
            'song': {
              'data': {
                'track_info': {
                  'mid': final mid,
                  'album': {'mid': final String album}
                }
              }
            }
          }) {
        if (mid == id && RegExp(r'^[a-zA-Z0-9]{1,64}$').hasMatch(album)) {
          return Uri.https(
              'y.gtimg.cn', '/music/photo_new/T002R300x300M000$album.jpg');
        }
      }
    } else if (data case {'songs': [final Map song]}) {
      if (song['id'].toString() != id) return null;
      final album = song['album'] ?? song['al'];
      if (album is Map) return validate(album['picUrl']);
    }
    return null;
  }
}
