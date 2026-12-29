import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:starry/features/chat/data/companion_store.dart';

abstract final class RoleAvatarStore {
  static final images = ValueNotifier<Map<String, Uint8List>>({});
  static final backgrounds = ValueNotifier<Map<String, int>>({});
  static const backgroundPalette = <int>[
    0xFFFBECE4, // Warm Peach
    0xFFF6ECE1, // Warm Cream
    0xFFFDF1DD, // Warm Honey
    0xFFF5E8DF, // Soft Apricot
    0xFFF3EBE3, // Warm Oat
    0xFFFAE9E0, // Soft Blush
    0xFFF5EFE6, // Milk Tea
    0xFFF8EAE4, // Warm Rose
  ];
  static const _legacyPalettes = <List<int>>[
    <int>[
      0xFFFBECF0, // Old Rose
      0xFFF6EEE7, // Old Cream
      0xFFEEF1E9, // Old Sage
      0xFFECF0F4, // Old Blue
      0xFFF0EDF5, // Old Lavender
      0xFFF8EFE8, // Old Peach
      0xFFEDF3EF, // Old Mint
      0xFFF5EDF2, // Old Mauve
    ],
    <int>[
      0xFFFCE6ED,
      0xFFF5EDDC,
      0xFFEAF0E4,
      0xFFE7EFF7,
      0xFFEEE8F6,
      0xFFF8E9DF,
      0xFFE3F1ED,
      0xFFF3E7EF,
    ],
  ];
  static final _roleIds = <String, String>{};
  static final _colorsById = <String, int>{};
  static final _loadingColors = <String>{};
  static final _storage = CompanionStore();
  static int _generation = 0;
  static String? _userId;
  static final assets = <String, String>{};
  static final _encoded = <String, String?>{};
  static final _currentRoles = <String>{};

  // A fixed hash keeps first paint stable, including before disk reads finish.
  static int _defaultBackground(String identity) {
    var hash = 2166136261;
    for (final unit in identity.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0xFFFFFFFF;
    }
    return backgroundPalette[hash % backgroundPalette.length];
  }

  static int backgroundFor(String? name) =>
      backgrounds.value[name] ??
      _defaultBackground(_roleIds[name] ?? name ?? '');

  static void _registerBackground(String name, String? roleId) {
    if (roleId == null || roleId.isEmpty) return;
    _roleIds[name] = roleId;
    final color =
        _colorsById.putIfAbsent(roleId, () => _defaultBackground(roleId));
    if (backgrounds.value[name] != color) {
      backgrounds.value = {...backgrounds.value, name: color};
    }
    final userId = _userId;
    if (userId != null && _loadingColors.add(roleId)) {
      _restoreBackground(userId, roleId, _generation);
    }
  }

  static Future<void> _restoreBackground(
      String userId, String roleId, int generation) async {
    try {
      final key = 'avatar_background:$roleId';
      final saved = await _storage.read(userId, key);
      if (generation != _generation || userId != _userId) return;
      // Keep previous pale colors valid if the palette changes in a later app.
      final valid = saved is int &&
          saved >= 0xFF000000 &&
          saved <= 0xFFFFFFFF &&
          ((saved >> 16) & 255) >= 200 &&
          ((saved >> 8) & 255) >= 200 &&
          (saved & 255) >= 200;
      if (valid) {
        // Migrate any saved color outside the current warm editorial palette.
        int restored;
        if (backgroundPalette.contains(saved)) {
          restored = saved;
        } else {
          int? mapped;
          for (final legacy in _legacyPalettes) {
            final idx = legacy.indexOf(saved);
            if (idx >= 0) {
              mapped = backgroundPalette[idx % backgroundPalette.length];
              break;
            }
          }
          restored = mapped ?? _defaultBackground(roleId);
        }
        _colorsById[roleId] = restored;
        final updated = {...backgrounds.value};
        for (final entry in _roleIds.entries) {
          if (entry.value == roleId) updated[entry.key] = restored;
        }
        if (!mapEquals(updated, backgrounds.value)) backgrounds.value = updated;
        if (restored != saved) await _storage.write(userId, key, restored);
      } else {
        await _storage.write(userId, key, _colorsById[roleId]);
      }
    } catch (error) {
      // Avatar rendering remains available if local storage is unavailable.
      debugPrint('Could not restore companion avatar background: $error');
    }
  }

  static void selectUser(String userId) {
    if (_userId == userId) return;
    clear();
    _userId = userId;
  }

  // Length and a sample of the compressed PNG data distinguish historical
  // catalog portraits from user uploads with the same asset name.
  static const _legacyPortraits = <int, (String, String)>{
    796924: (
      '2xqsoSX1UN1d4977HZ5hnT+ed+9u+5CELyEJ4Od3XX1JqmFr73dXv7XWs+5130Ak',
      'boyfriend'
    ),
    477180: (
      'BAngIt0cv3jyOR13etPyH7tPf993SUAkJQoEsH9VXef0CX26d3fvs9b7Put5CC0t',
      'chairman'
    ),
    817108: (
      'sqTWPHWrp6rurumc8wx7WPePvZ9T1bJJGDIQ2N+P2+qurqpz6gxPr7X2b/1+QCQS',
      'colleague'
    ),
    934644: (
      'JiQh0x1rOMPee631vr8/1tqnKoh299fqh7qe5KYqt06d2nufU+e8wzMAGRkZGRkZ',
      'confidant'
    ),
    743360: (
      'EkijATTQQKO60VP1VPOUmWfY4z+vyRf/zuwCCNigDIEg8T8RWRm565x99v73Pmt/',
      'executive'
    ),
    975212: (
      'T3qv7S5n+SzP74/PudUR9TczDoqO5/161au6u26de++5t+95lvcCdOjQoUOHDh06',
      'fitness'
    ),
    681560: (
      'xJREDSQIEgTBAsGZJZEimQLIQhVqQE05vOnee87Zw1r+Y5/7MgXNakoCgf2LyMqs',
      'ig_jiaqi'
    ),
    638228: (
      'iJVA5tGxyoMslaRSzWd6p9+wp+f+sX/n2OkLDd0JfYm9P0u1qlSqes8571t663n2',
      'ig_meiko'
    ),
    608132: (
      'wAKUGEvISMgWUhqNT0/v6Q05RcQdfsOZdv9xzu9GSMZtGxDI6Hy0tDJexI07xY0b',
      'ig_rookie'
    ),
    653604: (
      'KIg0UIDdDT3VdMY9ruGZfu8fz7P2qSYgegUEen0/PVTtc84e1l57nd/wHYAWLVq0',
      'ig_shy'
    ),
    637916: (
      'sikWSYEEyKIIgiyQIFBkETXfIfPkOWcP77CWP7w7EwWIjJYlskWC+wfcqluZ92ae',
      'ig_wei'
    ),
    881104: (
      'kkZImp6o0aSezhXPOU/YYb1/7Oecasnc64RBoP2FZoaa7grnVJ9aa+9fABKJRCKR',
      'senior_brother'
    ),
    941980: (
      'BFIAiALARKGrZFUiq7K/zel3u5rZDD/sUw0KAAmIEogC1hdx4p57czcn115nrfHP',
      'xiaofan'
    ),
  };

  static void set(String? name, String? encoded,
      {String? asset, String? roleId, bool fallback = false}) {
    if (name == null) return;
    _registerBackground(name, roleId);
    // Group membership stores a historical portrait, sometimes null. It may
    // fill an unknown role, but must never replace its current profile image.
    if (fallback && _currentRoles.contains(name)) return;
    if (!fallback) _currentRoles.add(name);
    if (encoded != null && encoded.length > 256) {
      final preset = _legacyPortraits[encoded.length];
      if (preset != null && encoded.startsWith(preset.$1, 160)) {
        asset = 'assets/images/${preset.$2}.png';
        encoded = null;
      }
    }
    final assetChanged = asset != null && assets[name] != asset;
    if (asset != null) assets[name] = asset;
    if (_encoded.containsKey(name) && _encoded[name] == encoded) {
      if (assetChanged) images.value = Map.of(images.value);
      return;
    }
    _encoded[name] = encoded;
    final updated = Map<String, Uint8List>.from(images.value);
    if (encoded == null) {
      updated.remove(name);
    } else {
      try {
        updated[name] = base64Decode(encoded);
      } on FormatException {
        updated.remove(name);
      }
    }
    images.value = updated;
  }

  static void clear() {
    _generation++;
    _userId = null;
    _roleIds.clear();
    _colorsById.clear();
    _loadingColors.clear();
    backgrounds.value = {};
    assets.clear();
    _encoded.clear();
    _currentRoles.clear();
    images.value = {};
  }
}
