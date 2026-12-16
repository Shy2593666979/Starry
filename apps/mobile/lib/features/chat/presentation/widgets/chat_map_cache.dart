import 'package:flutter/widgets.dart';

/// Bounded session cache for chat cards and decoded map tiles.
class ChatMapCache {
  static final _cards = <(String, String, String?), Map<String, dynamic>>{};
  static final _images = <NetworkImage, (ImageStream, ImageStreamListener)>{};
  static String? _token;
  static void _scope(String? token) {
    if (_token != token) {
      clear();
      _token = token;
    }
  }

  static void clear() {
    for (final (stream, listener) in _images.values) {
      stream.removeListener(listener);
    }
    _images.clear();
    _cards.clear();
    _token = null;
  }

  static Map<String, dynamic>? get(String? token, String kind, String id,
      [String? mode]) {
    if (token == null) return null;
    _scope(token);
    return _cards[(kind, id, mode)];
  }

  static void put(
      String? token, String kind, String id, Map<String, dynamic> value,
      [String? mode]) {
    if (token == null || token != _token) return;
    _cards[(kind, id, mode)] = value;
    if (_cards.length > 64) _cards.remove(_cards.keys.first);
  }

  static void retain(String url, String? token) {
    if (token == null) return;
    _scope(token);
    final image =
        NetworkImage(url, headers: {'Authorization': 'Bearer $token'});
    if (_images.containsKey(image)) return;
    if (_images.length >= 8) _release(_images.keys.first);
    final stream = image.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, _) => info.dispose(),
        onError: (Object e, StackTrace? s) => _release(image));
    _images[image] = (stream, listener);
    stream.addListener(listener);
  }

  static void _release(NetworkImage image) {
    final entry = _images.remove(image);
    if (entry != null) entry.$1.removeListener(entry.$2);
  }
}
