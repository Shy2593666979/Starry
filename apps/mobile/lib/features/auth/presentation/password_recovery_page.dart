import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/birthday_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:starry/features/auth/presentation/verification.dart';

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({
    required this.gateway,
    this.onPasswordChanged,
    this.useCodes = false,
    super.key,
  });

  final AccountGateway gateway;
  final bool useCodes;
  final VoidCallback? onPasswordChanged;

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _username = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  DateTime? _birthday;
  bool _busy = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;

  String? _ticket;
  bool get _first => widget.useCodes && _ticket == null;
  bool get _changing => widget.onPasswordChanged != null;

  @override
  void dispose() {
    for (final controller in [_phone, _username, _code, _password, _confirm]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (!widget.useCodes && !_changing && _birthday == null) {
      setState(() => _error = '请选择注册时填写的生日');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.useCodes) {
        final api = widget.gateway as VerificationGateway;
        if (_first) {
          final proof = await api.verifyReset(_phone.text.trim(), _code.text);
          if (mounted) setState(() => _ticket = proof);
          return;
        }
        await api.resetVerified(_phone.text.trim(), _ticket!, _password.text);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('密码已重置，请重新登录')));
          Navigator.pop(context);
        }
      } else if (_changing) {
        await widget.gateway.changePassword(_code.text, _password.text);
        if (mounted) {
          Navigator.pop(context);
          widget.onPasswordChanged!();
        }
      } else {
        await widget.gateway.resetPassword(
          phone: _phone.text.trim(),
          username: _username.text.trim(),
          birthday: _birthday!,
          newPassword: _password.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('密码已重置，请重新登录')));
        Navigator.pop(context);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          if (widget.useCodes && error.statusCode == 400) {
            _ticket = null;
            _code.clear();
          }
          _error = error.message;
        });
      }
    } on Exception {
      if (mounted) setState(() => _error = '操作失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('星语'),
        centerTitle: true,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
          children: [
            TodayPageHero(
              title: _changing
                  ? '修改密码'
                  : _ticket != null
                      ? '设置新密码'
                      : '找回密码',
              fontSize: 35,
              subtitleSize: 20.5,
              top: 29,
              bottom: 31,
              subtitle: widget.useCodes
                  ? (_first ? '通过手机验证码重置密码。' : '为你的账号设置新密码。')
                  : _changing
                      ? '为你的账号设置新密码。'
                      : '核对注册手机号、用户昵称和生日后，即可设置新密码。',
            ),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(18, 15, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_first) ...[
                    _sectionLabel('手机号'),
                    _pillBox(
                        leading: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('+86',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary)),
                          const SizedBox(width: 12),
                          Container(width: 1, height: 26, color: c.divider)
                        ]),
                        child: TextFormField(
                            controller: _phone,
                            enabled: !_busy,
                            keyboardType: TextInputType.phone,
                            style:
                                TextStyle(fontSize: 19, color: c.textPrimary),
                            decoration: const InputDecoration(
                                hintText: '请输入手机号',
                                hintStyle: TextStyle(
                                    fontSize: 19, fontWeight: FontWeight.w500),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none),
                            validator: (v) => RegExp(r'^1[0-9]{10}$')
                                    .hasMatch(v?.trim() ?? '')
                                ? null
                                : '请输入有效手机号')),
                    const SizedBox(height: 32),
                    _sectionLabel('验证码'),
                    _pillBox(
                        child: CodeField(
                            gateway: widget.gateway as VerificationGateway,
                            phone: _phone,
                            code: _code,
                            purpose: 'reset')),
                    const SizedBox(height: 8),
                  ] else ...[
                    if (widget.useCodes) _sectionLabel('新密码'),
                    if (!_changing && !widget.useCodes) ...[
                      _sectionLabel('手机号'),
                      _field(
                        _phone,
                        icon: TodaySymbol.phone,
                        hint: '请输入手机号',
                        keyboardType: TextInputType.phone,
                      ),
                      _sectionLabel('注册昵称'),
                      _field(
                        _username,
                        icon: TodaySymbol.profile,
                        hint: '请输入注册时的昵称',
                      ),
                      _sectionLabel('注册生日'),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _pillBox(
                          onTap: _busy
                              ? null
                              : () async {
                                  final date = await showBirthdayPicker(
                                    context,
                                    initialDate: _birthday,
                                  );
                                  if (date != null && mounted) {
                                    setState(() => _birthday = date);
                                  }
                                },
                          leading: TodayIcon(
                            TodaySymbol.calendar,
                            size: 24,
                            color: c.textSecondary,
                          ),
                          trailing: TodayIcon(
                            TodaySymbol.chevronRight,
                            size: 21,
                            color: c.textPrimary,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              _birthday == null
                                  ? '请选择注册时填写的生日'
                                  : '${_birthday!.year} 年 ${_birthday!.month.toString().padLeft(2, '0')} 月 ${_birthday!.day.toString().padLeft(2, '0')} 日',
                              style: TextStyle(
                                fontSize: 16,
                                color: _birthday == null
                                    ? c.textSecondary
                                    : c.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _sectionLabel('设置新密码'),
                    ],
                    if (_changing) ...[
                      _sectionLabel('当前密码'),
                      _field(
                        _code,
                        icon: TodaySymbol.lock,
                        hint: '请输入当前密码',
                        obscure: _obscureCurrent,
                        onToggleObscure: () =>
                            setState(() => _obscureCurrent = !_obscureCurrent),
                        minLength: 8,
                      ),
                      _sectionLabel('新密码'),
                    ],
                    _field(
                      _password,
                      icon: TodaySymbol.lock,
                      hint: '请输入新密码',
                      obscure: _obscureNew,
                      onToggleObscure: () =>
                          setState(() => _obscureNew = !_obscureNew),
                      minLength: 8,
                    ),
                    _sectionLabel('确认新密码'),
                    _field(
                      _confirm,
                      icon: TodaySymbol.lock,
                      hint: '请再次输入新密码',
                      obscure: _obscureConfirm,
                      onToggleObscure: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                      confirm: true,
                    ),
                  ],
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 6),
                child: Text(
                  _error!,
                  style: TextStyle(color: c.danger, fontSize: 14),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: ApricotFooter(
        child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? '正在验证…'
                      : _changing
                          ? '确认修改'
                          : _first
                              ? '下一步'
                              : '确认重置密码',
                ),
              ),
            )),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: TodayColors.of(context).textPrimary,
          ),
        ),
      );

  Widget _pillBox({
    required Widget child,
    Widget? leading,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final c = TodayColors.of(context);
    final box = Container(
      constraints: BoxConstraints(minHeight: _first ? 56 : 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.isDark ? c.wash : const Color(0x99FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: c.isDark ? c.cardBorder : const Color(0xFFD5E2F2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: 10),
          ],
          Expanded(child: child),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    );
    return onTap == null
        ? box
        : GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: box,
          );
  }

  Widget _field(
    TextEditingController controller, {
    required TodaySymbol icon,
    required String hint,
    TextInputType? keyboardType,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    int minLength = 1,
    bool confirm = false,
  }) {
    final c = TodayColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: confirm ? 0 : 24),
      child: _pillBox(
        leading: icon == TodaySymbol.lock
            ? null
            : TodayIcon(icon, size: 24, color: c.textSecondary),
        trailing: onToggleObscure == null
            ? null
            : GestureDetector(
                onTap: onToggleObscure,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: TodayIcon(
                    TodaySymbol.eye,
                    size: 26,
                    color: obscure ? c.textSecondary : c.textPrimary,
                  ),
                ),
              ),
        child: TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          enabled: !_busy,
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w500, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: c.textSecondary),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
          validator: (value) => confirm && value != _password.text
              ? '两次密码不一致'
              : (value?.length ?? 0) < minLength
                  ? '请填写有效信息'
                  : null,
        ),
      ),
    );
  }
}
