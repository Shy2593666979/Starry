import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'dart:async';

import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class IncomingCallPage extends StatefulWidget {
  const IncomingCallPage({
    required this.gateway,
    required this.invitation,
    super.key,
  });

  final CallInvitationGateway gateway;
  final IncomingCallInvitation invitation;

  @override
  State<IncomingCallPage> createState() => _IncomingCallPageState();
}

class _IncomingCallPageState extends State<IncomingCallPage> {
  static const _deviceChannel = MethodChannel('starry/device_tools');

  Timer? _timer;
  int _secondsLeft = 30;
  bool _busy = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    unawaited(_startRinging());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateRemaining();
    });
  }

  void _updateRemaining() {
    final seconds =
        widget.invitation.expiresAt.difference(DateTime.now()).inSeconds;
    if (seconds <= 0) {
      if (!_finished) unawaited(_miss());
      return;
    }
    if (mounted) setState(() => _secondsLeft = seconds.clamp(1, 30));
  }

  Future<void> _startRinging() async {
    try {
      await _deviceChannel.invokeMethod<void>('startIncomingCallRinging');
    } on MissingPluginException {
      // Widget tests and non-Android targets do not provide the native channel.
    } on PlatformException {
      // The incoming-call UI remains usable if ringtone playback is unavailable.
    }
  }

  Future<void> _stopRinging() async {
    try {
      await _deviceChannel.invokeMethod<void>('stopIncomingCallRinging');
    } on MissingPluginException {
      // No native ringtone on this platform.
    } on PlatformException {
      // Nothing else is required when stopping an unavailable ringtone.
    }
  }

  Future<void> _accept() async {
    if (_busy || _finished) return;
    setState(() => _busy = true);
    try {
      await widget.gateway.acceptCallInvitation(widget.invitation.id);
      _finished = true;
      await _stopRinging();
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showCenterToast(context, '接听失败：$error');
    }
  }

  Future<void> _reject() async {
    if (_busy || _finished) return;
    _finished = true;
    setState(() => _busy = true);
    await _stopRinging();
    try {
      await widget.gateway.rejectCallInvitation(widget.invitation.id);
    } on Exception {
      // The UI should still close if the invitation expired while rejecting.
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _miss() async {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    await _stopRinging();
    try {
      await widget.gateway.missCallInvitation(widget.invitation.id);
    } on Exception {
      // The server also expires stale invitations when they are read again.
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_stopRinging());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_reject());
      },
      child: ApricotScaffold(
        appBar: AppBar(
          title: const Text('语音邀请'),
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: BackButton(onPressed: _busy ? null : _reject),
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                0,
                MediaQuery.sizeOf(context).height < 710 ? 12 : 50,
                0,
                MediaQuery.sizeOf(context).height < 710 ? 20 : 64),
            child: Column(
              children: [
                AssistantAvatar(
                  role: widget.invitation.callerRole,
                  size: MediaQuery.sizeOf(context).height < 710 ? 136 : 228,
                  cornerRadius: 114,
                  backgroundColor: c.avatarBg,
                ),
                const SizedBox(height: 20),
                Text(
                  widget.invitation.callerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '邀请你进行语音通话',
                  style: TextStyle(
                    color: c.isDark ? c.textSecondary : const Color(0xFF263E5E),
                    fontSize: 21,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.timePillBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '$_secondsLeft 秒',
                    style: TextStyle(
                      color:
                          c.isDark ? c.textSecondary : const Color(0xFF263E5E),
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _IncomingCallAction(
                      label: '拒绝',
                      reject: true,
                      color: c.callRed,
                      onPressed: _busy ? null : _reject,
                    ),
                    _IncomingCallAction(
                      label: _busy ? '连接中' : '接听',
                      color: c.callGreen,
                      onPressed: _busy ? null : _accept,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IncomingCallAction extends StatelessWidget {
  const _IncomingCallAction({
    required this.label,
    this.reject = false,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final bool reject;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Column(
      children: [
        SizedBox.square(
          dimension: 82,
          child: Material(
            color: onPressed == null ? color.withValues(alpha: 0.55) : color,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Center(
                  child: Icon(
                      reject ? Icons.call_end_rounded : Icons.call_rounded,
                      size: 46,
                      color: Colors.white)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
