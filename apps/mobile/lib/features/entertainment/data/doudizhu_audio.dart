import 'dart:async';
import 'dart:collection';

import 'package:starry/features/chat/data/reply_audio_player.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Coordinates Dou Dizhu background music (looping AAC with ducking) and
/// companion table-phrase voice playback via the existing PCM ReplyAudioPlayer.
class DoudizhuAudioController {
  DoudizhuAudioController({
    this.bgmAsset = 'assets/entertainment/doudizhu_bgm.m4a',
    this.normalVolume = 0.24,
    this.duckedVolume = 0.07,
  });

  static const _channel = MethodChannel('starry/device_tools');
  static const _maxCacheEntries = 32;

  final String bgmAsset;
  final double normalVolume;
  final double duckedVolume;

  final ReplyAudioPlayer _voicePlayer = ReplyAudioPlayer();
  final LinkedHashMap<String, List<Uint8List>> _cache = LinkedHashMap();

  Uint8List? _bgmBytes;
  bool _bgmStarted = false;
  bool _bgmEnabled = true;
  bool _voiceEnabled = true;
  bool _disposed = false;
  bool _ducked = false;
  int _speechGen = 0;

  DoudizhuSpeechGateway? _activeGateway;

  bool get bgmEnabled => _bgmEnabled;
  bool get voiceEnabled => _voiceEnabled;

  Future<void> startBgm() async {
    if (_disposed || !_bgmEnabled) return;
    if (_bgmStarted) {
      await _invokeQuiet('resumeLoopBgm');
      await _applyVolume();
      return;
    }
    try {
      _bgmBytes ??= (await rootBundle.load(bgmAsset)).buffer.asUint8List();
      if (_disposed || !_bgmEnabled) return;
      await _channel.invokeMethod<void>('startLoopBgm', {
        'bytes': _bgmBytes,
        'volume': _ducked ? duckedVolume : normalVolume,
      });
      _bgmStarted = true;
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    } on Exception catch (e) {
      debugPrint('Doudizhu BGM unavailable: $e');
    }
  }

  Future<void> pauseBgm() async {
    if (!_bgmStarted) return;
    await _invokeQuiet('pauseLoopBgm');
  }

  Future<void> resumeBgm() async {
    if (_disposed || !_bgmEnabled) return;
    if (!_bgmStarted) {
      await startBgm();
      return;
    }
    await _invokeQuiet('resumeLoopBgm');
    await _applyVolume();
  }

  Future<void> setBgmEnabled(bool enabled) async {
    _bgmEnabled = enabled;
    if (enabled) {
      await resumeBgm();
    } else {
      await pauseBgm();
    }
  }

  Future<void> setVoiceEnabled(bool enabled) async {
    _voiceEnabled = enabled;
    if (!enabled) {
      await stopSpeech();
    }
  }

  Future<void> _setDucking(bool duck) async {
    if (_ducked == duck) return;
    _ducked = duck;
    if (_bgmStarted && _bgmEnabled) {
      await _applyVolume();
    }
  }

  Future<void> _applyVolume() =>
      _invokeQuiet('setLoopBgmVolume', _ducked ? duckedVolume : normalVolume);

  /// Speak a companion table phrase. Invokes [onAudioStarted] when the first
  /// audio frame actually begins playing so text and voice appear together.
  /// Returns true if audio played to completion.
  Future<bool> speakPhrase({
    required String roleId,
    required String text,
    required DoudizhuSpeechGateway? gateway,
    VoidCallback? onAudioStarted,
  }) async {
    final cleaned = text.trim();
    if (_disposed || !_voiceEnabled || gateway == null || cleaned.isEmpty) {
      return false;
    }
    final gen = ++_speechGen;
    _activeGateway?.stopDoudizhuSpeech();
    _activeGateway = gateway;
    await _voicePlayer.stop();
    if (_disposed || gen != _speechGen || !_voiceEnabled) return false;

    final cacheKey = '$roleId\u0000$cleaned';
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
    }

    var started = false;
    Future<void> markStarted() async {
      if (started) return;
      started = true;
      await _setDucking(true);
      if (!_disposed && gen == _speechGen && _voiceEnabled) {
        onAudioStarted?.call();
      }
    }

    try {
      if (cached != null && cached.isNotEmpty) {
        for (final chunk in cached) {
          if (_disposed || gen != _speechGen || !_voiceEnabled) return false;
          await _voicePlayer.add(chunk);
          await markStarted();
        }
        if (_disposed || gen != _speechGen || !_voiceEnabled) return false;
        await _voicePlayer.finish();
        return !_disposed && gen == _speechGen;
      }

      final recorded = <Uint8List>[];
      var totalBytes = 0;
      await for (final chunk in gateway.doudizhuSpeech(roleId, cleaned)) {
        if (_disposed || gen != _speechGen || !_voiceEnabled) return false;
        if (chunk.isEmpty) continue;
        if (totalBytes + chunk.length <= 512 * 1024) {
          recorded.add(Uint8List.fromList(chunk));
          totalBytes += chunk.length;
        }
        await _voicePlayer.add(chunk);
        await markStarted();
      }
      if (_disposed || gen != _speechGen || !_voiceEnabled) return false;
      if (recorded.isNotEmpty) {
        await _voicePlayer.finish();
        if (_cache.length >= _maxCacheEntries) {
          _cache.remove(_cache.keys.first);
        }
        _cache[cacheKey] = recorded;
        return !_disposed && gen == _speechGen;
      }
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } on Exception catch (e) {
      debugPrint('Doudizhu phrase speech skipped: $e');
      return false;
    } finally {
      if (gen == _speechGen) {
        await _setDucking(false);
      }
    }
  }

  Future<void> stopSpeech() async {
    _speechGen++;
    _activeGateway?.stopDoudizhuSpeech();
    _activeGateway = null;
    await _voicePlayer.stop();
    await _setDucking(false);
  }

  Future<void> dispose() async {
    _disposed = true;
    _speechGen++;
    _activeGateway?.stopDoudizhuSpeech();
    _activeGateway = null;
    await _voicePlayer.stop();
    if (_bgmStarted) {
      _bgmStarted = false;
      await _invokeQuiet('stopLoopBgm');
    }
    _cache.clear();
  }

  Future<void> _invokeQuiet(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
