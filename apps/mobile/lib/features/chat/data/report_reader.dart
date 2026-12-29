import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Absolute PCM byte offsets. Keep only a few seconds ahead of the playhead.
class ReportReader extends ChangeNotifier {
  ReportReader(this.open, this.cancel, this.checkpoint)
      : position = checkpoint['offset'] as int? ?? 0,
        paused = checkpoint.containsKey('offset');
  final Stream<Uint8List> Function() open;
  final VoidCallback cancel;
  final Map<String, dynamic> checkpoint;
  static const _device = MethodChannel('starry/device_tools');
  static const _second = 48000; // 24 kHz mono, signed 16-bit
  final _queue = Queue<({int start, Uint8List bytes})>();
  StreamSubscription<Uint8List>? _stream;
  Timer? _timer;
  Timer? _idle;
  int position, _received = 0, _sent = 0, _base = 0, _epoch = 0;
  bool paused, playing = false, _started = false, _done = false;
  bool _disposed = false;
  String? reason;
  Future<void>? _stopping;
  Duration get elapsed => Duration(milliseconds: position ~/ 48);

  void _resetStream() {
    unawaited(_stream?.cancel());
    _stream = null;
    cancel();
    _queue.clear();
    _received = 0;
    _done = false;
  }

  void _buffer(Uint8List data) {
    final start = _received;
    _received += data.length;
    if (_received <= position || data.isEmpty) return;
    _queue.add((start: start, bytes: data));
    if (_received - position >= 4 * _second && _stream?.isPaused == false) {
      _stream!.pause();
    }
  }

  Future<void> play() async {
    if (playing || _disposed) return;
    _idle?.cancel();
    final epoch = ++_epoch;
    playing = true;
    paused = false;
    reason = null;
    notifyListeners();
    await _stopping;
    if (_epoch != epoch) return;
    _base = _sent = position;
    try {
      _stream ??= open().timeout(const Duration(seconds: 12)).listen(_buffer,
          onDone: () => _done = true,
          onError: (Object e) => pause(message: '朗读连接中断', reconnect: true),
          cancelOnError: true);
      await _pump(epoch);
    } catch (_) {
      if (_epoch == epoch) pause(message: '朗读暂时不可用', reconnect: true);
    }
  }

  Future<void> _pump(int epoch) async {
    try {
      final status =
          (await _device.invokeListMethod<Object>('reportAudioStatus'))!;
      if (_epoch != epoch) return;
      if (status[2] != true) {
        pause(message: '网络已断开', reconnect: true);
        return;
      }
      if (_started) {
        if (status[1] != true) {
          pause(message: '播放已中断');
          return;
        }
        final previous = elapsed.inSeconds;
        position = _base + (status[0] as int) * 2;
        if (elapsed.inSeconds != previous) notifyListeners();
      }
      while (_queue.isNotEmpty &&
          _queue.first.start + _queue.first.bytes.length <= position) {
        _queue.removeFirst();
      }
      if (_done && _queue.isEmpty) {
        if (!_started && _received == 0) {
          pause(message: '未收到语音', reconnect: true);
          return;
        }
        pause(completed: true, reconnect: true);
        return;
      }
      if (_received - position < 2 * _second && _stream?.isPaused == true) {
        _stream!.resume();
      }
      for (final part in _queue.toList()) {
        if (_sent >= position + _second) break;
        if (_sent >= part.start + part.bytes.length) continue;
        if (!_started) {
          _started = true;
          await _device.invokeMethod<void>('startReportAudio');
          if (_epoch != epoch) return;
        }
        while (_sent < part.start + part.bytes.length &&
            _sent < position + _second) {
          final from = _sent - part.start;
          final end = (from + 16000).clamp(0, part.bytes.length);
          await _device.invokeMethod<void>(
              'playReportAudio', Uint8List.sublistView(part.bytes, from, end));
          if (_epoch != epoch) return;
          _sent += end - from;
        }
      }
      _timer = Timer(const Duration(milliseconds: 250), () => _pump(epoch));
    } catch (_) {
      if (_epoch == epoch) pause(message: '播放已中断', reconnect: true);
    }
  }

  void pause(
      {String? message, bool reconnect = false, bool completed = false}) {
    if (!playing) return;
    ++_epoch;
    playing = false;
    paused = !completed;
    reason = message;
    _timer?.cancel();
    if (reconnect) {
      _resetStream();
    } else if (_stream?.isPaused == false) {
      _stream!.pause();
    }
    // Release a suspended HTTP response if the listener walks away.
    if (!reconnect && !_disposed) {
      _idle = Timer(const Duration(minutes: 1), _resetStream);
    }
    if (completed) {
      position = 0;
      checkpoint.remove('offset');
    } else {
      checkpoint['offset'] = position;
    }
    if (_started) {
      _started = false;
      _stopping = _stop(completed);
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _stop(bool completed) async {
    try {
      final frames = await _device.invokeMethod<int>('stopReportAudio');
      if (!completed && frames != null) {
        position = _base + frames * 2;
        checkpoint['offset'] = position;
        if (!_disposed) notifyListeners();
      }
    } on Exception {
      // Keep the last confirmed playhead if the activity has gone away.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _idle?.cancel();
    pause();
    _resetStream();
    super.dispose();
  }
}
