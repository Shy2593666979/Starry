import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:starry/core/widgets/center_toast.dart';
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
  static const _device = MethodChannel('starry/device_tools');
  static const _audio = EventChannel('starry/audio_stream');
  BytesBuilder _buffer = BytesBuilder(copy: false);
  StreamSubscription<dynamic>? _subscription;
  Uint8List? _recorded;
  bool _recording = false;
  bool _busy = false;
  bool _playing = false;
  bool _consent = false;
  int _byteCount = 0;
  List<double> _levels = const [];

  void _measure(Uint8List chunk) {
    final pcm = ByteData.sublistView(chunk);
    var peak = 0;
    for (var i = 0; i + 1 < pcm.lengthInBytes; i += 2) {
      final sample = pcm.getInt16(i, Endian.little).abs();
      if (sample > peak) peak = sample;
    }
    _levels = [..._levels.skip(1), (peak / 350).clamp(3.0, 42.0)];
  }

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
      _levels = List.filled(_ReadingWave.bars.length, 3.0);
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
        _measure(chunk);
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
    final c = TodayColors.of(context);
    final seconds = (_byteCount / 32000).floor();
    final timeStr =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final hasRecorded = _recorded != null;
    final timer = Text('$timeStr / 01:00',
        textAlign: TextAlign.center,
        style: TextStyle(
            fontSize: 25,
            height: 1.3,
            fontWeight: FontWeight.w500,
            color: c.textSecondary));
    return PopScope(
      canPop: !_busy,
      child: ApricotScaffold(
        appBar: AppBar(
          toolbarHeight: 66,
          title: const Text('星语'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(13, 6, 13, 12),
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(30, 21, 20, 19),
                child: Column(children: [
                  Text(hasRecorded ? '确认录音' : '录制你的声音',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 35,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary)),
                  const SizedBox(height: 10),
                  Text(
                      hasRecorded ? '请确认录音效果，或重新录制。' : '请自然地朗读下面这段话，至少录制 15 秒。',
                      style: TextStyle(
                          fontSize: 18.5,
                          height: 1.45,
                          color: c.textSecondary)),
                ])),
            TodayGlassCard(
                radius: 22,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Center(
                    child: Text(
                        _recording || hasRecorded
                            ? voiceReadingText
                            : '星语，\n让沟通更温暖，\n让陪伴更长久。',
                        textAlign: _recording || hasRecorded
                            ? TextAlign.start
                            : TextAlign.center,
                        style: TextStyle(
                            fontSize: _recording || hasRecorded ? 17 : 25,
                            height: 1.48,
                            fontWeight: _recording || hasRecorded
                                ? FontWeight.w400
                                : FontWeight.w600,
                            color: c.textPrimary)))),
            if (!hasRecorded) ...[
              const SizedBox(height: 12),
              TodayGlassCard(
                  radius: 22,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  child: SizedBox(
                      height: 48,
                      child: CustomPaint(
                          painter: _ReadingWave(
                              c.isDark
                                  ? const Color(0xff93c8ff)
                                  : const Color(0xff417cc2),
                              _recording ? _levels : null)))),
              if (!_recording) ...[const SizedBox(height: 8), timer],
            ] else ...[
              const SizedBox(height: 12),
              TodayGlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
                child: Column(
                  children: [
                    const TodayWaveMeter(height: 56),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        TodayPillButton(
                          label: _playing ? '停止' : '试听',
                          leading: TodayIcon(
                            TodaySymbol.play,
                            size: 14,
                            color: c.textPrimary,
                          ),
                          onPressed: _play,
                        ),
                        const Spacer(),
                        Text(
                          timeStr,
                          style: TextStyle(fontSize: 16, color: c.textPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TodayPillButton(
                  label: '重新录制',
                  onPressed: _busy ? null : _start,
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: ApricotFooter(
          bottom: hasRecorded ? 14 : 33,
          child: hasRecorded
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _consent = !_consent),
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _consent,
                              activeColor: c.primaryBg,
                              checkColor: c.primaryFg,
                              shape: const CircleBorder(),
                              side: BorderSide(
                                color: c.textSecondary,
                                width: 1.3,
                              ),
                              onChanged: (value) =>
                                  setState(() => _consent = value ?? false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '这是我的声音，或我已获得声音本人的授权',
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 13),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: !_consent || _busy
                            ? null
                            : () async {
                                await _device
                                    .invokeMethod<void>('stopPreviewAudio');
                                if (context.mounted) {
                                  Navigator.of(context).pop(_recorded);
                                }
                              },
                        child: const Text('使用这段录音复刻'),
                      ),
                    ),
                  ],
                )
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  if (_recording) timer,
                  const SizedBox(height: 2),
                  if (_recording)
                    Text(
                      seconds < 15
                          ? '再录 ${15 - seconds} 秒即可完成'
                          : '已达到 15 秒，可以结束录音',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: c.textSecondary,
                      ),
                    ),
                  SizedBox(height: _recording ? 12 : 0),
                  Center(
                    child: GestureDetector(
                      onTap: _busy ? null : (_recording ? _stop : _start),
                      child: Container(
                        width: 99,
                        height: 99,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _recording ? c.callRed : c.primaryBg,
                          gradient: _recording
                              ? null
                              : LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                      const Color(0xfff9fbff),
                                      const Color(0xffcddfff)
                                    ]),
                          boxShadow: [
                            BoxShadow(
                              color: (_recording ? c.callRed : c.primaryBg)
                                  .withValues(alpha: 0.09),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: _recording
                              ? const Icon(
                                  Icons.stop_rounded,
                                  size: 32,
                                  color: Colors.white,
                                )
                              : inkArt('mini-microphone', 62),
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                      onPressed: _busy ? null : (_recording ? _stop : _start),
                      child: Text(_recording ? '结束录音' : '点击开始录制',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary)))
                ]),
        ),
      ),
    );
  }
}

class _ReadingWave extends CustomPainter {
  const _ReadingWave(this.color, this.levels);
  final Color color;
  final List<double>? levels;
  static const bars = [
    5,
    9,
    12,
    8,
    16,
    21,
    13,
    8,
    16,
    26,
    37,
    29,
    20,
    13,
    9,
    6,
    12,
    20,
    29,
    40,
    28,
    18,
    12,
    8,
    14,
    22,
    30,
    21,
    13,
    8,
    5,
    9,
    14,
    10,
    5,
    3
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / bars.length;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (gap * .48).clamp(1.0, 4.5);
    for (var i = 0; i < bars.length; i++) {
      final x = (i + .5) * gap;
      final h = (levels?[i] ?? bars[i]) * size.height / 96;
      final strength = (1 - (2 * x / size.width - 1).abs()) * 1.65;
      paint.color = color.withValues(alpha: strength.clamp(.22, 1.0));
      canvas.drawLine(Offset(x, size.height / 2 - h),
          Offset(x, size.height / 2 + h), paint);
    }
  }

  @override
  bool shouldRepaint(_ReadingWave oldDelegate) =>
      oldDelegate.levels != levels || oldDelegate.color != color;
}
