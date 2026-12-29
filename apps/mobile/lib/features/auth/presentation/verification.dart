import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';

class CodeField extends StatefulWidget {
  const CodeField(
      {required this.gateway,
      required this.phone,
      required this.code,
      required this.purpose,
      this.checkingMode = false,
      super.key})
      : assert(gateway != null || purpose == 'register');
  final VerificationGateway? gateway;
  final bool checkingMode;
  final TextEditingController phone, code;
  final String purpose;
  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  // UI-only registration rehearsal. Never authorizes login or password reset.
  ({String phone, String code, DateTime expires})? _demo;

  String? _validate(String? input) {
    if (input?.length != 6) return '请输入6位验证码';
    if (widget.gateway != null) return null;
    final demo = _demo;
    if (demo == null || demo.phone != widget.phone.text.trim()) {
      return '请先获取验证码';
    }
    if (!DateTime.now().isBefore(demo.expires)) return '验证码已过期';
    return demo.code == input ? null : '验证码错误';
  }

  Timer? timer;
  int seconds = 0;
  bool sending = false;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> send() async {
    final phone = widget.phone.text.trim();
    void notice(String text) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
    if (!RegExp(r'^1[0-9]{10}$').hasMatch(phone)) {
      notice('请输入有效的 11 位手机号');
      return;
    }
    setState(() => sending = true);
    try {
      final gateway = widget.gateway;
      final String value;
      if (gateway == null) {
        if (widget.purpose != 'register' || widget.checkingMode) return;
        value = Random.secure().nextInt(1000000).toString().padLeft(6, '0');
        _demo = (
          phone: phone,
          code: value,
          expires: DateTime.now().add(const Duration(minutes: 5))
        );
      } else {
        value = await gateway.requestCode(phone, widget.purpose);
      }
      if (!mounted || phone != widget.phone.text.trim()) return;
      widget.code.clear();
      setState(() => seconds = 60);
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() => seconds--);
        if (seconds == 0) t.cancel();
      });
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  backgroundColor: TodayColors.of(ctx).solidSurface,
                  title: Text('测试验证码',
                      textAlign: TextAlign.center,
                      style: Theme.of(ctx)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('仅供体验，不会发送短信',
                        style: TextStyle(color: TodayColors.of(ctx).subInk)),
                    const SizedBox(height: 12),
                    SelectableText(value,
                        style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                            letterSpacing: 4, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    Text('5 分钟内有效，仅可使用一次。',
                        textAlign: TextAlign.center,
                        style: Theme.of(ctx).textTheme.bodyMedium)
                  ]),
                  actions: [
                    SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text('知道了',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                        color: TodayColors.of(ctx).primaryFg,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700))))
                  ]));
    } on Exception catch (e) {
      if (mounted) notice(e is ApiException ? e.message : '验证码获取失败，请重试');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Row(children: [
      Expanded(
          child: TextFormField(
              controller: widget.code,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6)
              ],
              style: TextStyle(
                  fontSize: widget.purpose == 'reset' ? 19 : 16,
                  fontWeight: widget.purpose == 'reset'
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: c.textPrimary),
              decoration: InputDecoration(
                  hintText: widget.purpose == 'reset' ? '请输入验证码' : '验证码',
                  hintStyle: TextStyle(
                      fontSize: widget.purpose == 'reset' ? 19 : 16,
                      fontWeight: widget.purpose == 'reset'
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: c.textSecondary),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero),
              validator: _validate)),
      Container(height: 26, width: 1, color: c.divider),
      TextButton(
          onPressed:
              widget.checkingMode || sending || seconds > 0 ? null : send,
          style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: c.primaryBg,
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: widget.purpose == 'reset' ? 16 : 14,
                  fontWeight: widget.purpose == 'reset'
                      ? FontWeight.w700
                      : FontWeight.w600)),
          child: Text(seconds > 0
              ? '$seconds 秒'
              : sending
                  ? '获取中'
                  : '获取验证码'))
    ]);
  }
}
