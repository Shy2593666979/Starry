import 'package:bingo/features/chat/presentation/widgets/voice_playback_queue.dart';
import 'package:bingo/features/chat/presentation/widgets/bubble_message_menu.dart';
import 'dart:async';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/chat/data/message_presentation_store.dart';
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
      pulse.repeat(reverse: true);
    } else {
      pulse.stop();
    }
    setState(() => playing = active);
  }

  (bool, bool, bool, Object?, Object?, bool, bool, bool)? _lastSignature;
  late final pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 650));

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
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '语音消息，$seconds 秒',
                button: true,
                child: GestureDetector(
                  onTap: _play,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: (106 + seconds * 2).clamp(118, 190).toDouble(),
                    height: 32,
                    child: Row(children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: _voiceOrange,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 24,
                          child: Icon(
                            playing
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _VoiceWave(playing: playing, pulse: pulse),
                      ),
                      const SizedBox(width: 9),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 46),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$seconds″',
                              style: const TextStyle(
                                  fontSize: 15, color: Color(0xFF28201C))),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              if (data['transcript_visible'] == true)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_transcript,
                        style: const TextStyle(fontSize: 14, height: 1.45))),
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
          right: -14,
          top: 8,
          child: Semantics(
              label: '未收听',
              child: const DecoratedBox(
                  key: ValueKey('voice-unheard'),
                  decoration: BoxDecoration(
                      color: Color(0xfffa5151), shape: BoxShape.circle),
                  child: SizedBox.square(dimension: 8)))),
    ]);
  }
}

const _voiceOrange = Color(0xFFDF600E);

class _VoiceWave extends StatelessWidget {
  const _VoiceWave({required this.playing, required this.pulse});

  final bool playing;
  final Animation<double> pulse;
  static const _heights = <double>[4, 8, 15, 21, 13, 6, 4, 8, 16, 10, 13, 7, 4];

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: pulse,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (i, height) in _heights.indexed)
              Flexible(
                child: Container(
                  width: 2.6,
                  height: playing
                      ? 3 +
                          (height - 3) *
                              (i.isEven
                                  ? .4 + .6 * pulse.value
                                  : 1 - .6 * pulse.value)
                      : height,
                  decoration: const BoxDecoration(
                    color: _voiceOrange,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
          ],
        ),
      );
}
