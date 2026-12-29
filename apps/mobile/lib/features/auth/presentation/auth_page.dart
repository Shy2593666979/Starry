import 'package:starry/core/design/ink_style.dart';
import 'dart:async';
import 'package:starry/features/auth/presentation/verification.dart';
import 'dart:io';

import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/password_recovery_page.dart';
import 'package:starry/features/auth/presentation/user_agreement_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

String authFailureMessage(Object error) {
  if (error is TimeoutException) return '连接超时，请切换网络后重试';
  if (error is TlsException) return '安全连接失败，请检查手机时间和网络代理';
  if (error is SocketException) {
    if (error.message.contains('Failed host lookup')) {
      return '无法解析服务地址，请检查私人 DNS 或切换网络';
    }
    final code = error.osError?.errorCode;
    if (code == 1 || code == 13) return '联网被拒绝，请检查星语的 WLAN 和移动数据权限';
    return '无法连接服务器，请检查星语联网权限或切换网络${code == null ? '' : '（$code）'}';
  }
  if (error is HttpException) return '连接已中断，请重试';
  if (error is FormatException) return '服务返回的数据异常，请稍后重试';
  if (error is PlatformException) return '无法读写本机登录信息，请重试';
  if (error is ApiException) {
    if ((error.statusCode ?? 0) >= 500) return '服务暂时不可用（${error.statusCode}）';
    return error.message;
  }
  return '登录服务暂时不可用，请稍后重试';
}

enum _AuthMode { login, register }

class AuthPage extends StatefulWidget {
  const AuthPage({
    required this.gateway,
    required this.onAuthenticated,
    super.key,
  });

  final AuthGateway gateway;
  final Future<void> Function(AuthResult) onAuthenticated;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _codes = false, _sms = false, _checkingCodes = false;
  final _code = TextEditingController();
  @override
  void initState() {
    super.initState();
    final gateway = widget.gateway;
    if (gateway is VerificationGateway) {
      _checkingCodes = true;
      _loadCodeMode(gateway as VerificationGateway);
    }
  }

  Future<void> _loadCodeMode(VerificationGateway gateway) async {
    var enabled = false;
    try {
      enabled = await gateway
          .previewCodesEnabled()
          .timeout(const Duration(seconds: 5));
    } on Exception {
      // Older deployments do not expose the preview-code endpoint.
    }
    if (!mounted) return;
    setState(() {
      _codes = enabled;
      _checkingCodes = false;
    });
  }

  _AuthMode _mode = _AuthMode.login;
  bool _obscurePassword = true;
  bool _agreed = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_agreed) {
      showCenterToast(context, '请先阅读并同意用户协议和隐私政策');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final phone = _phoneController.text.trim();
      final result = _sms
          ? await (widget.gateway as VerificationGateway)
              .loginVerified(phone, _code.text)
          : _codes && _mode == _AuthMode.register
              ? await (widget.gateway as VerificationGateway)
                  .registerVerified(phone, _passwordController.text, _code.text)
              : _mode == _AuthMode.login
                  ? await widget.gateway.login(
                      _phoneController.text.trim(), _passwordController.text)
                  : await widget.gateway.register(
                      _phoneController.text.trim(), _passwordController.text);
      if (mounted) await widget.onAuthenticated(result);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _switchMode(_AuthMode next) {
    if (_submitting) return;
    setState(() {
      _mode = next;
      _sms = false;
      _code.clear();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final isLogin = _mode == _AuthMode.login;
    final subColor = c.textSecondary;
    final available = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final space = ((available - 620) / 160).clamp(0.0, 1.0);

    return PaperBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: !isLogin
              ? IconButton(
                  tooltip: '返回登录',
                  onPressed: () => _switchMode(_AuthMode.login),
                  icon: TodayIcon(
                    TodaySymbol.chevronLeft,
                    size: 22,
                    color: c.textPrimary,
                  ),
                )
              : null,
          title: Text(
            isLogin ? '登录' : '注册',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 4 + 24 * space, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset(
                          isLogin
                              ? 'assets/ink/login.webp'
                              : 'assets/ink/register.webp',
                          height: 62 + 66 * space,
                          fit: BoxFit.contain,
                          cacheWidth: 760,
                          excludeFromSemantics: true),
                      SizedBox(height: 10 + 10 * space),
                      Center(
                          child: InkTitle(Text(isLogin ? '欢迎回来' : '创建账号',
                              style: TextStyle(
                                  fontSize: 29,
                                  height: 1.3,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary)))),
                      SizedBox(height: 22 + 12 * space),
                      TodayGlassCard(
                        radius: 22,
                        padding:
                            EdgeInsets.fromLTRB(15, 3 * space, 12, 3 * space),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              constraints:
                                  BoxConstraints(minHeight: 56 + 8 * space),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom:
                                      BorderSide(color: c.divider, width: 1),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const SizedBox(width: 4),
                                  const CustomPaint(
                                      size: Size.square(26),
                                      painter: _FieldArt(_Detail.phone)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [
                                        AutofillHints.telephoneNumber
                                      ],
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: '手机号',
                                        hintStyle: TextStyle(
                                          color: subColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        filled: false,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                vertical: 14),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                      ),
                                      validator: (value) {
                                        final phone = value?.trim() ?? '';
                                        if (!RegExp(r'^\+?[0-9]{6,20}$')
                                            .hasMatch(phone)) {
                                          return '请输入有效手机号';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isLogin || _sms)
                              Container(
                                  constraints:
                                      BoxConstraints(minHeight: 56 + 8 * space),
                                  decoration: BoxDecoration(
                                      border: Border(
                                          bottom:
                                              BorderSide(color: c.divider))),
                                  child: Row(children: [
                                    const SizedBox(width: 4),
                                    const CustomPaint(
                                        size: Size.square(26),
                                        painter: _FieldArt(_Detail.code)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: CodeField(
                                            key: ValueKey(_mode),
                                            gateway: _codes
                                                ? widget.gateway
                                                    as VerificationGateway
                                                : null,
                                            checkingMode: _checkingCodes,
                                            phone: _phoneController,
                                            code: _code,
                                            purpose:
                                                isLogin ? 'login' : 'register'))
                                  ])),
                            if (!_sms)
                              Container(
                                constraints:
                                    BoxConstraints(minHeight: 56 + 8 * space),
                                decoration: isLogin
                                    ? BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                              color: c.divider, width: 1),
                                        ),
                                      )
                                    : null,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 4),
                                    const CustomPaint(
                                        size: Size.square(26),
                                        painter: _FieldArt(_Detail.lock)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: isLogin
                                            ? const [AutofillHints.password]
                                            : const [AutofillHints.newPassword],
                                        onFieldSubmitted: (_) => _submit(),
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '密码',
                                          hintStyle: TextStyle(
                                            color: subColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w400,
                                          ),
                                          filled: false,
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 14),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          errorBorder: InputBorder.none,
                                          focusedErrorBorder: InputBorder.none,
                                        ),
                                        validator: (value) =>
                                            (value?.length ?? 0) < 8
                                                ? '密码至少需要 8 位'
                                                : null,
                                      ),
                                    ),
                                    IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                          minWidth: 40, minHeight: 44),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      tooltip:
                                          _obscurePassword ? '显示密码' : '隐藏密码',
                                      icon: TodayIcon(
                                        TodaySymbol.eye,
                                        size: 24,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (isLogin)
                              SizedBox(
                                height: 50,
                                child: Row(children: [
                                  if (_codes)
                                    Expanded(
                                        child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: TextButton(
                                                style: TextButton.styleFrom(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 4)),
                                                onPressed: _submitting
                                                    ? null
                                                    : () {
                                                        setState(() {
                                                          _sms = !_sms;
                                                          _code.clear();
                                                          _error = null;
                                                        });
                                                      },
                                                child: Text(
                                                    _sms ? '密码登录' : '验证码登录',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelLarge
                                                        ?.copyWith(
                                                            fontSize: 14,
                                                            color: c.accent,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w500))))),
                                  if (!_codes) const Spacer(),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      final gateway = widget.gateway;
                                      if (gateway is AccountGateway) {
                                        Navigator.of(context).push<void>(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                PasswordRecoveryPage(
                                              useCodes: _codes,
                                              gateway:
                                                  gateway as AccountGateway,
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 6),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '忘记密码？',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: subColor,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          TodayIcon(
                                            TodaySymbol.chevronRight,
                                            size: 17,
                                            color: c.textPrimary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ]),
                              ),
                          ],
                        ),
                      ),
                      if (_error case final error?)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            error,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.danger,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      SizedBox(height: 20 + 10 * space),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.primaryBg,
                          foregroundColor: c.primaryFg,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(52),
                          elevation: 0,
                          textStyle:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.primaryFg,
                                ),
                              )
                            : Text(isLogin ? '登录' : '注册并登录'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              c.isDark ? c.buttonBg : const Color(0x66FFFFFF),
                          foregroundColor: c.isDark ? c.textPrimary : subColor,
                          side: BorderSide(color: c.cardBorder, width: 1),
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(52),
                          textStyle:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _switchMode(
                                isLogin ? _AuthMode.register : _AuthMode.login),
                        child: Text(isLogin ? '注册' : '返回登录'),
                      ),
                      const SizedBox(height: 18),
                      _agreement(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _agreement() {
    final c = TodayColors.of(context);
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 30,
              child: Checkbox(
                value: _agreed,
                activeColor: c.primaryBg,
                checkColor: c.primaryFg,
                side: BorderSide(color: c.textSecondary, width: 1.2),
                shape: const CircleBorder(),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: (value) => setState(() => _agreed = value ?? false),
              ),
            ),
            Text(
              '我已阅读并同意',
              style: TextStyle(fontSize: 13.5, color: c.textSecondary),
            ),
            _agreementLink('《用户协议》'),
            Text(
              '和',
              style: TextStyle(fontSize: 13.5, color: c.textSecondary),
            ),
            _agreementLink('《隐私政策》'),
          ],
        ),
      ),
    );
  }

  Widget _agreementLink(String label) {
    final c = TodayColors.of(context);
    return InkWell(
      onTap: label == '《用户协议》'
          ? () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const UserAgreementPage()))
          : () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const PrivacyPolicyPage())),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            color: c.accent,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

enum _Detail { phone, lock, code }

class _FieldArt extends CustomPainter {
  const _FieldArt(this.detail);
  final _Detail detail;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xff20365b)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();
    void panel(Rect rect, double radius, Color color) {
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(shape, fill..color = color);
      canvas.drawRRect(shape, ink);
    }

    canvas.translate(13, 13);
    canvas.rotate(-.075);
    switch (detail) {
      case _Detail.phone:
        panel(const Rect.fromLTRB(-7, -10, 7, 10), 3, const Color(0xffbbd9ff));
        canvas.drawLine(const Offset(-2, -7), const Offset(2, -7), ink);
        canvas.drawCircle(const Offset(0, 6.5), 1.2, fill..color = ink.color);
      case _Detail.lock:
        canvas.drawPath(
            Path()
              ..moveTo(-5, 0)
              ..lineTo(-5, -4)
              ..cubicTo(-5, -12, 5, -12, 5, -4)
              ..lineTo(5, 0),
            ink);
        panel(const Rect.fromLTRB(-8, -2, 8, 10), 3, const Color(0xffffdf8c));
        canvas.drawCircle(const Offset(0, 3), 1.5, fill..color = ink.color);
        canvas.drawLine(const Offset(0, 4), const Offset(0, 6), ink);
      case _Detail.code:
        panel(const Rect.fromLTRB(-10, -7, 10, 8), 3, const Color(0xffffc6bd));
        canvas.drawPath(
            Path()
              ..moveTo(-9, -5)
              ..lineTo(0, 2)
              ..lineTo(9, -5),
            ink);
    }
    canvas.drawLine(const Offset(9, -8), const Offset(11, -10),
        ink..color = const Color(0xffefa32b));
  }

  @override
  bool shouldRepaint(_FieldArt oldDelegate) => detail != oldDelegate.detail;
}
