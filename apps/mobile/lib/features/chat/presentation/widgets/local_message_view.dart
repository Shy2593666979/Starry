import 'package:starry/features/chat/presentation/widgets/voice_playback_queue.dart';
import 'package:starry/features/chat/presentation/widgets/bubble_message_menu.dart';
import 'dart:async';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/message_presentation_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared menu and presentation for both human and AI messages in either chat.
class LocalMessageView extends StatefulWidget {
  const LocalMessageView(
      {required this.account,
      required this.messageKey,
      required this.text,
      required this.isUser,
      required this.builder,
      this.onReply,
      this.beforePlayback,
      this.queue,
      this.voiceClip,
      this.loadVoiceClip,
      super.key});
  final VoicePlaybackQueue? queue;
  final String account, messageKey, text;
  final bool isUser;
  final Map<String, dynamic>? voiceClip;
  final Future<Uint8List> Function(String)? loadVoiceClip;
  final Widget Function(Widget? voice) builder;
  final VoidCallback? onReply;
  final Future<void> Function()? beforePlayback;
  @override
  State<LocalMessageView> createState() => _LocalMessageViewState();
}

class _LocalMessageViewState extends State<LocalMessageView>
    with SingleTickerProviderStateMixin {
  late MessagePresentationStore store;
  late final VoicePlaybackQueue _queue = widget.queue ?? VoicePlaybackQueue();
  bool _ownsQueue = false;
  bool playing = false, failed = false;
  void _playbackChanged() {
    final active = _queue.value == widget.messageKey;
    if (active == playing) return;
    if (active) {
      pulse.repeat();
    } else {
      pulse.reset();
    }
    setState(() => playing = active);
  }

  (bool, bool, bool, Object?, Object?, bool, bool, bool)? _lastSignature;
  late final pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1080));

  @override
  void initState() {
    super.initState();
    _ownsQueue = widget.queue == null;
    _queue.addListener(_playbackChanged);
    _playbackChanged();
    _bind();
    _warmClip();
  }

  Future<void> _warmClip() async {
    final id = widget.voiceClip?['id'] as String?;
    final load = widget.loadVoiceClip;
    if (id == null || load == null || widget.isUser) return;
    final source = store;
    try {
      await source.load();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted ||
          source != store ||
          widget.voiceClip?['id'] != id ||
          source.item(widget.messageKey)['hidden'] == true) {
        return;
      }
      await source.replyAudio(id, load);
    } catch (_) {
      // Tap retries a failed speculative download.
    }
  }

  (bool, bool, bool, Object?, Object?, bool, bool, bool) _signature() {
    final data = store.item(widget.messageKey);
    return (
      store.ready,
      data['hidden'] == true,
      data['voice'] == true,
      data['duration_ms'],
      data['transcript'],
      data['transcript_visible'] == true,
      data['transcription_pending'] == true,
      data['heard'] == true,
    );
  }

  void _bind() {
    store = MessagePresentationStore.forAccount(widget.account);
    _lastSignature = _signature();
    store.addListener(_changed);
    unawaited(store.load().then((_) => _changed()).catchError((Object _) {
      if (mounted) setState(() => failed = true);
    }));
  }

  void _changed() {
    if (!mounted) return;
    final next = _signature();
    if (next == _lastSignature) return;
    _lastSignature = next;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant LocalMessageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account != widget.account ||
        oldWidget.voiceClip?['id'] != widget.voiceClip?['id']) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _warmClip();
      });
    }
    if (oldWidget.account != widget.account) {
      store.removeListener(_changed);
      _queue.stop(key: oldWidget.messageKey);
      _bind();
    } else if (oldWidget.messageKey != widget.messageKey) {
      _lastSignature = _signature();
      _playbackChanged();
    }
  }

  @override
  void dispose() {
    _queue.removeListener(_playbackChanged);
    if (_ownsQueue) _queue.dispose();
    store.removeListener(_changed);
    pulse.dispose();
    super.dispose();
  }

  Future<void> _update(Map<String, dynamic> values) async {
    try {
      await store.update(widget.messageKey, values);
    } catch (_) {
      if (mounted) showCenterToast(context, '无法保存本机消息设置，请重试');
    }
  }

  String get _transcript =>
      store.item(widget.messageKey)['transcript'] as String? ?? widget.text;

  Future<void> _menu(LongPressStartDetails details) async {
    unawaited(HapticFeedback.lightImpact());
    unawaited(SystemSound.play(SystemSoundType.click));
    final voice = widget.voiceClip != null ||
        store.item(widget.messageKey)['voice'] == true;
    final transcriptVisible =
        store.item(widget.messageKey)['transcript_visible'] == true;
    final box = context.findRenderObject() as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final action = await showBubbleMessageMenu(context,
        anchor: anchor,
        pressPosition: details.globalPosition,
        actions: [
          if (widget.onReply != null)
            const BubbleMessageAction('reply', '引用回复', Icons.reply_rounded),
          if (voice)
            BubbleMessageAction('transcribe',
                transcriptVisible ? '取消转文字' : '转文字', Icons.text_fields_rounded),
          const BubbleMessageAction('copy', '复制', Icons.copy_rounded),
          const BubbleMessageAction(
              'delete', '删除', Icons.delete_outline_rounded),
        ]);
    if (!mounted) return;
    switch (action) {
      case 'reply':
        widget.onReply?.call();
      case 'transcribe':
        if (transcriptVisible) {
          await _update({'transcript_visible': false});
        } else if (store.item(widget.messageKey)['transcription_pending'] ==
            true) {
          showCenterToast(context, '语音正在后台识别，请稍后再试');
        } else if (_transcript.trim().isEmpty) {
          showCenterToast(context, '没有识别到文字');
        } else {
          await _update({'transcript_visible': true});
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: _transcript));
        if (mounted) showCenterToast(context, '已复制');
      case 'delete':
        _queue.stop(key: widget.messageKey);
        await _update({'hidden': true});
    }
  }

  Future<void> _play() => _queue.toggle(
      store: store,
      key: widget.messageKey,
      clipId: widget.voiceClip?['id'] as String?,
      incoming: !widget.isUser,
      load: widget.loadVoiceClip,
      before: widget.beforePlayback,
      onError: (message) {
        if (mounted) showCenterToast(context, message);
      });

  @override
  Widget build(BuildContext context) {
    if (!store.ready) {
      if (!failed) return const SizedBox.shrink();
      return TextButton(
          onPressed: () {
            setState(() => failed = false);
            unawaited(
                store.load().then((_) => _changed()).catchError((Object _) {
              if (mounted) setState(() => failed = true);
            }));
          },
          child: const Text('本机消息设置加载失败，点击重试'));
    }
    final data = store.item(widget.messageKey);
    if (data['hidden'] == true) return const SizedBox.shrink();
    Widget? voice;
    if (widget.voiceClip != null || data['voice'] == true) {
      final c = TodayColors.of(context);
      final ink = c.bubbleText;
      final seconds =
          (((widget.voiceClip?['duration_ms'] ?? data['duration_ms']) as num? ??
                      1000) /
                  1000)
              .ceil();
      voice = VoiceBar(
          unheard: !widget.isUser &&
              widget.voiceClip != null &&
              !playing &&
              data['heard'] != true,
          child: Column(
            crossAxisAlignment: widget.isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '语音消息，$seconds 秒',
                value: playing ? '正在播放，点击停止' : '点击播放',
                button: true,
                child: GestureDetector(
                  onTap: _play,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: (67 + seconds * 4).clamp(74, 176).toDouble(),
                    height: 24,
                    child: Row(
                      textDirection:
                          widget.isUser ? TextDirection.rtl : TextDirection.ltr,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(
                            key: const ValueKey('voice-arcs'),
                            size: const Size.square(24),
                            painter: _VoiceArcs(
                              outgoing: widget.isUser,
                              playing: playing,
                              pulse: MediaQuery.disableAnimationsOf(context)
                                  ? null
                                  : pulse,
                              color: c.isDark
                                  ? const Color(0xffb7ccff)
                                  : const Color(0xff425f9f),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$seconds″',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    height: 1.2,
                                    color: ink)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (data['transcript_visible'] == true)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_transcript,
                        style:
                            TextStyle(fontSize: 14, height: 1.45, color: ink))),
            ],
          ));
    }

    return GestureDetector(
        onLongPressStart: _menu,
        behavior: HitTestBehavior.translucent,
        child: widget.builder(voice));
  }
}

/// Keep the unread marker outside the surface, even with custom bubble skins.
class VoiceBar extends StatelessWidget {
  const VoiceBar({required this.unheard, required this.child, super.key});
  final bool unheard;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
  static Widget decorate(Widget? voice, Widget surface) {
    if (voice is! VoiceBar || !voice.unheard) return surface;
    return Stack(clipBehavior: Clip.none, children: [
      surface,
      Positioned(
          right: -17,
          top: 17,
          child: Semantics(
              label: '未收听',
              child: const DecoratedBox(
                  key: ValueKey('voice-unheard'),
                  decoration: BoxDecoration(
                      color: Color(0xfffa5151), shape: BoxShape.circle),
                  child: SizedBox.square(dimension: 9)))),
    ]);
  }
}

class _VoiceArcs extends CustomPainter {
  _VoiceArcs({
    required this.outgoing,
    required this.playing,
    required this.pulse,
    required this.color,
  }) : super(repaint: pulse);

  final bool outgoing;
  final bool playing;
  final Animation<double>? pulse;
  final Color color;

  static final _arcs = [
    Path()
      ..moveTo(5, 9)
      ..quadraticBezierTo(7.6, 12, 5, 15),
    Path()
      ..moveTo(10, 6)
      ..quadraticBezierTo(15, 12, 10, 18),
    Path()
      ..moveTo(15, 2.5)
      ..quadraticBezierTo(23, 12, 15, 21.5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (outgoing) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final phase = pulse?.value ?? 0;
    for (var i = 0; i < _arcs.length; i++) {
      final lit = !playing ||
          i == 0 ||
          (pulse == null ? i == 1 : phase >= i * .25 && phase < .94);
      paint.color = lit ? color : color.withAlpha(41);
      canvas.drawPath(_arcs[i], paint);
    }
    if (outgoing) canvas.restore();
  }

  @override
  bool shouldRepaint(_VoiceArcs old) =>
      old.outgoing != outgoing ||
      old.playing != playing ||
      old.pulse != pulse ||
      old.color != color;
}
