import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/shared/widgets/birthday_picker_sheet.dart';
import 'package:flutter/material.dart';

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage(
      {required this.gateway, this.onPasswordChanged, super.key});
  final AccountGateway gateway;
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
  String? _error;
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
    if (!_changing && _birthday == null) {
      setState(() => _error = '请选择注册时填写的生日');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_changing) {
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
            newPassword: _password.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('密码已重置，请重新登录')));
        Navigator.pop(context);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = '操作失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ApricotScaffold(
      appBar:
          AppBar(title: Text(_changing ? '修改密码' : '找回密码'), centerTitle: true),
      body: Form(
          key: _form,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                ApricotPanel(
                    featured: true,
                    padding: const EdgeInsets.symmetric(
                        vertical: 21, horizontal: 16),
                    child: Column(children: [
                      const ApricotCircleIcon(Icons.lock_outline_rounded,
                          size: 56, iconSize: 24),
                      const SizedBox(height: 10),
                      Text(_changing ? '修改密码' : '找回密码',
                          style: ApricotScaffold.h1Style),
                      const SizedBox(height: 6),
                      Text(
                          _changing
                              ? '修改成功后，所有设备需要重新登录。'
                              : '核对注册手机号、用户昵称和生日后，即可设置新密码。',
                          style: ApricotScaffold.smallStyle,
                          textAlign: TextAlign.center)
                    ])),
                const SizedBox(height: 12),
                if (!_changing) ...[
                  _field(_phone, '注册手机号', hint: '请输入手机号'),
                  _field(_username, '用户昵称', hint: '请输入注册时的昵称'),
                  ApricotPanel(
                      child: ApricotRow(
                          title: '生日',
                          trailingText: _birthday == null
                              ? '选择生日'
                              : '${_birthday!.year} 年 ${_birthday!.month} 月 ${_birthday!.day} 日',
                          showDivider: false,
                          onTap: _busy
                              ? null
                              : () async {
                                  final date = await showBirthdayPicker(context,
                                      initialDate: _birthday);
                                  if (date != null && mounted) {
                                    setState(() => _birthday = date);
                                  }
                                })),
                  const SizedBox(height: 12),
                ],
                if (_changing)
                  _field(_code, '当前密码',
                      hint: '••••••••', secret: true, minLength: 8),
                _field(_password, '新密码（至少 8 位）',
                    hint: '••••••••', secret: true, minLength: 8),
                _field(_confirm, '再次输入新密码',
                    hint: '请再次输入密码', secret: true, confirm: true),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_error!,
                          style: const TextStyle(color: ApricotScaffold.danger))),
              ])),
      bottomNavigationBar: ApricotFooter(
          child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy
                      ? '正在验证…'
                      : _changing
                          ? '确认修改'
                          : '验证并重置密码')))));

  Widget _field(TextEditingController controller, String label,
          {String? hint,
          bool secret = false,
          int minLength = 1,
          bool confirm = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ApricotFieldBox(
              label: label,
              child: TextFormField(
                  controller: controller,
                  obscureText: secret,
                  enabled: !_busy,
                  style:
                      const TextStyle(fontSize: 15, color: ApricotScaffold.ink),
                  decoration: InputDecoration(
                      hintText: hint,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none),
                  validator: (value) => confirm && value != _password.text
                      ? '两次密码不一致'
                      : (value?.length ?? 0) < minLength
                          ? '请填写有效信息'
                          : null)));
}
