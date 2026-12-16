import 'package:bingo/core/design/apricot_scaffold.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:bingo/core/widgets/center_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const voiceReadingText = '今天的阳光很温暖，窗外的树叶轻轻摇动。'
    '我想用自己的声音，和你分享生活里的小事。'
    '开心的时候，我们一起笑；遇到困难的时候，也可以慢慢说。'
    '不用着急，每一天都有新的可能。希望这段声音，能带给你一点温暖和陪伴。';

Uint8List recordingWav(Uint8List pcm) {
  final bytes = Uint8List(44 + pcm.length);
  final header = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  header.setUint32(4, 36 + pcm.length, Endian.little);
  bytes.setRange(8, 16, 'WAVEfmt '.codeUnits);
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, 16000, Endian.little);
  header.setUint32(28, 32000, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  header.setUint32(40, pcm.length, Endian.little);
  bytes.setRange(44, bytes.length, pcm);
  return bytes;
}

bool recordingHasSignal(Uint8List pcm) {
  final data = ByteData.sublistView(pcm);
  var lowest = 32767;
  var highest = -32768;
  for (var offset = 0; offset + 1 < pcm.length; offset += 2) {
    final sample = data.getInt16(offset, Endian.little);
    if (sample < lowest) lowest = sample;
    if (sample > highest) highest = sample;
    if (highest - lowest >= 32) return true;
  }
  return false;
}

class VoiceRecordPage extends StatefulWidget {
  const VoiceRecordPage({super.key});

  @override
  State<VoiceRecordPage> createState() => _VoiceRecordPageState();
}

class _VoiceRecordPageState extends State<VoiceRecordPage>
    with WidgetsBindingObserver {
  static const _device = MethodChannel('bingo/device_tools');
  static const _audio = EventChannel('bingo/audio_stream');
  BytesBuilder _buffer = BytesBuilder(copy: false);
  StreamSubscription<dynamic>? _subscription;
  Uint8List? _recorded;
  bool _recording = false;
  bool _busy = false;
  bool _playing = false;
  bool _consent = false;
  int _byteCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_recording) unawaited(_stop());
      unawaited(_device.invokeMethod<void>('stopPreviewAudio'));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_device.invokeMethod<void>('stopAudioCapture'));
    unawaited(_device.invokeMethod<void>('stopPreviewAudio'));
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  Future<void> _start() async {
    if (_busy || _recording) return;
    setState(() {
      _busy = true;
      _recorded = null;
      _byteCount = 0;
    });
    _buffer = BytesBuilder(copy: false);
    try {
      await _device.invokeMethod<void>('stopPreviewAudio');
      _subscription = _audio.receiveBroadcastStream().listen((dynamic event) {
        if (!mounted || !_recording) return;
        final remaining = 32000 * 60 - _byteCount;
        if (remaining <= 0) return;
        final received = event as Uint8List;
        final chunk = received.length > remaining
            ? Uint8List.sublistView(received, 0, remaining)
            : received;
        _buffer.add(chunk);
        setState(() => _byteCount += chunk.length);
        if (_byteCount >= 32000 * 60) unawaited(_stop());
      }, onError: (Object error) {
        if (mounted) {
          showCenterToast(context, '录音中断，请重新录制');
          unawaited(_stop(discard: true));
        }
      });
      await _device.invokeMethod<void>('startAudioCapture');
      if (!mounted) {
        await _device.invokeMethod<void>('stopAudioCapture');
        return;
      }
      setState(() => _recording = true);
    } on PlatformException catch (error) {
      await _subscription?.cancel();
      _subscription = null;
      if (mounted) showCenterToast(context, error.message ?? '请允许使用麦克风后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop({bool discard = false}) async {
    if (!_recording || _busy) return;
    setState(() => _busy = true);
    try {
      await _device.invokeMethod<void>('stopAudioCapture');
      await _subscription?.cancel();
      _subscription = null;
      final data = _buffer.takeBytes();
      if (!mounted) return;
      if (!discard && data.length < 32000 * 15) {
        showCenterToast(context, '录音时间太短，请重新录制');
      }
      final hasSignal = recordingHasSignal(data);
      if (!discard && data.length >= 32000 * 15 && !hasSignal) {
        showCenterToast(context, '录音没有检测到声音，请检查麦克风后重新录制');
      }
      setState(() {
        _recording = false;
        _recorded =
            !discard && data.length >= 32000 * 15 && hasSignal ? data : null;
      });
    } on PlatformException {
      if (mounted) {
        setState(() {
          _recording = false;
          _recorded = null;
        });
        showCenterToast(context, '录音保存失败，请重新录制');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _play() async {
    if (_playing) {
      await _device.invokeMethod<void>('stopPreviewAudio');
      return;
    }
    setState(() => _playing = true);
    try {
      await _device.invokeMethod<void>(
          'playPreviewAudio', recordingWav(_recorded!));
    } on PlatformException {
      if (mounted) showCenterToast(context, '录音播放失败，请重试');
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (_byteCount / 32000).floor();
    final timeStr =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return PopScope(
        canPop: !_busy,
        child: ApricotScaffold(
          appBar: AppBar(title: const Text('录制你的声音'), centerTitle: true),
          body: SafeArea(
              top: false,
              bottom: false,
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    ApricotPanel(
                        featured: true,
                        padding: const EdgeInsets.symmetric(
                            vertical: 21, horizontal: 16),
                        child: Column(children: [
                          const Text('我的声音', style: ApricotScaffold.h2Style),
                          const SizedBox(height: 12),
                          const ApricotWaveform(barCount: 30, height: 32),
                          const SizedBox(height: 18),
                          SizedBox.square(
                              dimension: 158,
                              child: Stack(alignment: Alignment.center, children: [
                                Positioned.fill(
                                    child: CircularProgressIndicator(
                                        value: (_byteCount / (32000 * 60))
                                            .clamp(0.0, 1.0),
                                        strokeWidth: 7,
                                        backgroundColor:
                                            const Color(0xFFF6E6DA),
                                        color: ApricotScaffold.accent)),
                                Text(
                                    '${seconds.toString().padLeft(2, '0')} 秒',
                                    style: const TextStyle(
                                        fontSize: 30,
                                        color: Color(0xFF412B21),
                                        fontWeight: FontWeight.w500))
                              ])),
                          const SizedBox(height: 10),
                          Text(
                              _recording
                                  ? '录制中，读完后点击结束'
                                  : '至少录制 15 秒，最长 60 秒',
                              style: ApricotScaffold.smallStyle),
                        ])),
                    const SizedBox(height: 12),
                    ApricotPanel(
                        padding: const EdgeInsets.all(18),
                        child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(voiceReadingText,
                                  style: TextStyle(
                                      fontSize: 15,
                                      height: 1.85,
                                      color: ApricotScaffold.ink)),
                              SizedBox(height: 8),
                              Text('朗读文本', style: ApricotScaffold.smallStyle),
                            ])),
                    if (_recorded != null) ...[
                      const SizedBox(height: 12),
                      Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: ApricotScaffold.playerBg,
                              borderRadius: BorderRadius.circular(18)),
                          child: Row(children: [
                            ApricotPlayBadge(
                                playing: _playing, onTap: _play),
                            const SizedBox(width: 12),
                            const Expanded(
                                child: ApricotWaveform(barCount: 28)),
                            const SizedBox(width: 10),
                            Text(timeStr, style: ApricotScaffold.smallStyle),
                          ])),
                      const SizedBox(height: 10),
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _consent,
                          activeColor: ApricotScaffold.accent,
                          onChanged: (value) =>
                              setState(() => _consent = value ?? false),
                          title: const Text('这是我的声音，或我已获得声音本人的授权',
                              style: ApricotScaffold.smallStyle)),
                    ],
                  ])),
          bottomNavigationBar: ApricotFooter(
              child: _recorded != null
                  ? Row(children: [
                      Expanded(
                          flex: 55,
                          child: ApricotAltButton(
                              label: '重新录制',
                              onPressed: _busy ? null : _start)),
                      const SizedBox(width: 10),
                      Expanded(
                          flex: 100,
                          child: FilledButton(
                              onPressed: !_consent || _busy
                                  ? null
                                  : () async {
                                      await _device.invokeMethod<void>(
                                          'stopPreviewAudio');
                                      if (context.mounted) {
                                        Navigator.of(context).pop(_recorded);
                                      }
                                    },
                              child: const Text('使用这段录音复刻'))),
                    ])
                  : SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed:
                              _busy ? null : (_recording ? _stop : _start),
                          child: Text(_recording ? '结束录音' : '开始录音')))),
        ));
  }
}
