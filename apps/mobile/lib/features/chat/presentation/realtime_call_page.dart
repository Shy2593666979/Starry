import 'package:starry/shared/widgets/call_control.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RealtimeCallPage extends StatefulWidget {
  const RealtimeCallPage({
    required this.gateway,
    required this.assistantName,
    required this.assistantRole,
    required this.showCaptions,
    this.conversationId,
    this.callId,
    super.key,
  });

  final RealtimeCallGateway gateway;
  final String assistantName;
  final String? assistantRole;
  final String? conversationId;
  final String? callId;
  final bool showCaptions;

  @override
  State<RealtimeCallPage> createState() => _RealtimeCallPageState();
}

class _RealtimeCallPageState extends State<RealtimeCallPage> {
  static const _deviceChannel = MethodChannel('starry/device_tools');
  static const _audioChannel = EventChannel('starry/audio_stream');

  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSubscription;
  StreamSubscription<dynamic>? _audioSubscription;
  Timer? _durationTimer;
  final Completer<void> _serverEnded = Completer<void>();
  Duration _duration = Duration.zero;
  String _status = '正在连接…';
  String _userTranscript = '';
  String _assistantTranscript = '';
  String? _conversationId;
  bool _muted = false;
  bool _speaker = true;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    try {
      final socket = await widget.gateway.connectRealtimeCall(
        conversationId: widget.conversationId,
        callId: widget.callId,
      );
      if (!mounted) {
        await socket.close();
        return;
      }
      _socket = socket;
      _socketSubscription = socket.listen(
        _onSocketData,
        onError: (Object error) => _fail('连接已断开，请稍后重试'),
        onDone: () {
          if (!_ending) _fail('通话连接已结束');
        },
        cancelOnError: true,
      );
    } on Object catch (error) {
      _fail(error is ApiException ? error.message : '无法连接实时通话服务');
    }
  }

  Future<void> _onSocketData(dynamic data) async {
    if (data is List<int>) {
      await _deviceChannel.invokeMethod<void>(
        'playCallAudio',
        Uint8List.fromList(data),
      );
      return;
    }
    if (data is! String) return;
    final event = jsonDecode(data) as Map<String, dynamic>;
    switch (event['type']) {
      case 'ready':
        _conversationId = event['conversation_id'] as String?;
        await _startAudio();
        _socket?.add(jsonEncode({'type': 'client_audio_ready'}));
        _durationTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() => _duration += const Duration(seconds: 1));
        });
        _setStatus('正在聆听');
      case 'speech_started':
        await _deviceChannel.invokeMethod<void>('clearCallAudio');
        _setStatus('正在聆听');
      case 'assistant_speaking':
        if (mounted) {
          setState(() {
            if (widget.showCaptions) _assistantTranscript = '';
            _status = '对方正在说话';
          });
        }
      case 'response_done':
        _setStatus('正在聆听');
      case 'user_transcript.delta':
        _updateTranscript(
            user: '${event['text'] ?? ''}${event['stash'] ?? ''}');
      case 'user_transcript.done':
        _updateTranscript(user: event['text'] as String? ?? '');
      case 'assistant_transcript.delta':
        _updateTranscript(
          assistant: _assistantTranscript + (event['text'] as String? ?? ''),
        );
      case 'assistant_transcript.done':
        _updateTranscript(assistant: event['text'] as String? ?? '');
      case 'error':
        _fail(event['message'] as String? ?? '实时通话发生错误');
      case 'ended':
        _conversationId =
            event['conversation_id'] as String? ?? _conversationId;
        if (!_serverEnded.isCompleted) _serverEnded.complete();
        if (!_ending) unawaited(_finish(notifyServer: false));
    }
  }

  Future<void> _startAudio() async {
    _audioSubscription = _audioChannel.receiveBroadcastStream().listen(
      (dynamic data) {
        if (_muted || _ending) return;
        final socket = _socket;
        if (socket == null) return;
        if (data is Uint8List) {
          socket.add(data);
        } else if (data is List<int>) {
          socket.add(Uint8List.fromList(data));
        }
      },
      onError: (Object _) => _fail('无法读取麦克风'),
    );
    await _deviceChannel.invokeMethod<void>(
      'startCallAudio',
      {'speaker': _speaker},
    );
  }

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  void _updateTranscript({String? user, String? assistant}) {
    if (!mounted || !widget.showCaptions) return;
    setState(() {
      if (user != null) _userTranscript = user;
      if (assistant != null) _assistantTranscript = assistant;
    });
  }

  void _fail(String message) {
    if (!mounted || _ending) return;
    setState(() => _status = message);
  }

  Future<void> _toggleSpeaker() async {
    final enabled = !_speaker;
    await _deviceChannel.invokeMethod<void>('setCallSpeaker', enabled);
    if (mounted) setState(() => _speaker = enabled);
  }

  Future<void> _finish({bool notifyServer = true}) async {
    if (_ending) return;
    _ending = true;
    _durationTimer?.cancel();
    if (notifyServer) {
      _socket?.add(jsonEncode({'type': 'hangup'}));
    }
    await _audioSubscription?.cancel();
    await _deviceChannel.invokeMethod<void>('stopCallAudio');
    if (!_serverEnded.isCompleted) {
      try {
        await _serverEnded.future.timeout(const Duration(seconds: 4));
      } on TimeoutException {
        // Return even if the connection disappears during hangup.
      }
    }
    await _socketSubscription?.cancel();
    await _socket?.close(WebSocketStatus.normalClosure);
    if (mounted) Navigator.of(context).pop(_conversationId);
  }

  @override
  void dispose() {
    _ending = true;
    _durationTimer?.cancel();
    unawaited(_audioSubscription?.cancel());
    unawaited(_socketSubscription?.cancel());
    unawaited(_deviceChannel.invokeMethod<void>('stopCallAudio'));
    unawaited(_socket?.close(WebSocketStatus.normalClosure));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final minutes = _duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (_duration.inSeconds % 60).toString().padLeft(2, '0');
    final captionText = _assistantTranscript.isNotEmpty
        ? _assistantTranscript
        : _userTranscript;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_finish());
      },
      child: ApricotScaffold(
        appBar: AppBar(
          title: const Text('语音通话中'),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 36),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 10),
                        AssistantAvatar(
                            role: widget.assistantRole,
                            size: MediaQuery.sizeOf(context).height < 740
                                ? 132
                                : 220,
                            cornerRadius: 120,
                            backgroundColor: c.avatarBg),
                        const SizedBox(height: 14),
                        Text(
                          widget.assistantName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 31,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$minutes:$seconds',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                            color: c.isDark
                                ? c.textSecondary
                                : const Color(0xFF263E5E),
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (widget.showCaptions && captionText.isNotEmpty)
                          Text(
                            captionText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: c.textPrimary,
                            ),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          widget.showCaptions ? '通话字幕已开启 · $_status' : _status,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal:
                            MediaQuery.sizeOf(context).width > 360 ? 23 : 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        CallControl(
                            _muted
                                ? Icons.mic_off_outlined
                                : Icons.mic_none_rounded,
                            _muted ? '取消静音' : '静音',
                            () => setState(() => _muted = !_muted),
                            active: _muted),
                        CallControl(Icons.volume_up_outlined, '扬声器',
                            () => unawaited(_toggleSpeaker()),
                            active: _speaker),
                      ],
                    )),
                SizedBox(
                    height: MediaQuery.sizeOf(context).height < 710 ? 28 : 68),
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: FilledButton.icon(
                    onPressed: () => unawaited(_finish()),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.primaryBg,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      textStyle:
                          Theme.of(context).textTheme.labelLarge?.copyWith(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    icon: const Icon(Icons.call_end_rounded, size: 32),
                    label: const Text('挂断'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
