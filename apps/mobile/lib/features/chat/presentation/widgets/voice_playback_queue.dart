import 'dart:async';
import 'package:starry/features/chat/data/message_presentation_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Conversation-owned so recycling a row does not interrupt a voice sequence.
/// A null entry is a boundary (outgoing message, text or another non-voice item).
class VoicePlaybackQueue extends ValueNotifier<String?>
    with WidgetsBindingObserver {
  VoicePlaybackQueue({this.timeline}) : super(null) {
    WidgetsBinding.instance.addObserver(this);
  }
  final Iterable<String?> Function()? timeline;
  static const _device = MethodChannel('starry/device_tools');
  static VoicePlaybackQueue? _active;
  int _generation = 0;
  String? _pending;

  String? _next(String current, MessagePresentationStore store) {
    bool found = false;
    for (final id in timeline?.call() ?? const <String?>[]) {
      if (found) {
        if (id == null) return null;
        if (store.item('clip:$id')['hidden'] != true) return id;
      } else if (id == current) {
        found = true;
      }
    }
    return null;
  }

  void stop({String? key}) {
    if (key != null && key != _pending) return;
    _generation++;
    _pending = null;
    if (_active == this) {
      _active = null;
      if (value != null) {
        unawaited(_device
            .invokeMethod<void>('stopPreviewAudio')
            .catchError((Object _) {}));
      }
    }
    value = null;
  }

  Future<void> toggle(
      {required MessagePresentationStore store,
      required String key,
      required String? clipId,
      required bool incoming,
      required Future<Uint8List> Function(String)? load,
      required Future<void> Function()? before,
      required void Function(String) onError}) async {
    if (_pending == key) {
      stop();
      return;
    }
    _active?.stop();
    _active = this;
    final generation = ++_generation;
    _pending = key;
    final seen = <String>{};
    try {
      await before?.call();
      while (generation == _generation && seen.add(key)) {
        final id = clipId;
        final bytes = id == null
            ? await store.readVoice(key)
            : await store.replyAudio(id, load!);
        if (generation != _generation || store.item(key)['hidden'] == true) {
          return;
        }
        if (bytes == null || bytes.isEmpty) throw StateError('Missing audio');
        value = key;
        final completed =
            await _device.invokeMethod<bool>('playPreviewAudio', bytes);
        if (generation != _generation || completed == false) return;
        if (!incoming || id == null) return;
        if (store.item(key)['heard'] != true) {
          try {
            await store.update(key, {'heard': true});
          } catch (_) {
            if (generation == _generation) onError('无法保存本机收听状态');
          }
        }
        if (generation != _generation) return;
        value = null;
        clipId = _next(id, store);
        if (clipId == null) return;
        key = 'clip:$clipId';
        _pending = key;
      }
    } catch (_) {
      if (generation == _generation) onError('录音暂时无法播放，请重试');
    } finally {
      if (generation == _generation) {
        _active = null;
        _pending = null;
        value = null;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }
}
