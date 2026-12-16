import 'dart:convert';

import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/auth/presentation/avatar_crop_page.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/shared/widgets/birthday_picker_sheet.dart';
import 'package:bingo/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class UserSetupPage extends StatefulWidget {
  const UserSetupPage({
    required this.gateway,
    required this.profile,
    required this.onSaved,
    this.isEditing = false,
    super.key,
  });

  final UserDetailsGateway gateway;
  final UserProfile profile;
  final ValueChanged<UserProfile> onSaved;
  final bool isEditing;

  @override
  State<UserSetupPage> createState() => _UserSetupPageState();
}

class _UserSetupPageState extends State<UserSetupPage> {
  static const _device = MethodChannel('bingo/device_tools');
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nickname;
  DateTime? _birthday;
  String? _gender;
  String? _avatarData;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nickname = TextEditingController(text: widget.profile.username);
    _birthday = DateTime.tryParse(widget.profile.birthday ?? '');
    _gender = ['男', '女'].contains(widget.profile.gender)
        ? widget.profile.gender
        : null;
    _avatarData = widget.profile.userAvatarData;
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _chooseAvatar() async {
    try {
      final picked =
          await _device.invokeMapMethod<String, dynamic>('pickImage');
      if (!mounted || picked == null) return;
      final image = await Navigator.of(context).push<Uint8List>(
          MaterialPageRoute(
              builder: (_) =>
                  AvatarCropPage(image: picked['bytes'] as Uint8List)));
      if (mounted && image != null) {
        setState(() => _avatarData = base64Encode(image));
      }
    } on Exception {
      if (mounted) showCenterToast(context, '无法打开相册，请重试');
    }
  }

  Future<void> _chooseBirthday() async {
    final result = await showBirthdayPicker(context, initialDate: _birthday);
    if (mounted && result != null) setState(() => _birthday = result);
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_gender == null || _birthday == null) {
      showCenterToast(context, '请选择性别和生日');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.gateway.saveUserDetails(
          nickname: _nickname.text.trim(),
          gender: _gender!,
          birthday: _birthday!,
          avatarData: _avatarData);
      if (!mounted) return;
      widget.onSaved(result.user);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = '保存失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final birthdayText = _birthday == null
        ? '请选择生日'
        : '${_birthday!.year} 年 ${_birthday!.month} 月 ${_birthday!.day} 日';
    return ApricotScaffold(
      appBar: widget.isEditing
          ? AppBar(title: const Text('个人资料'), centerTitle: true)
          : null,
      body: SafeArea(
          top: !widget.isEditing,
          bottom: false,
          child: Form(
              key: _form,
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    if (!widget.isEditing) ...[
                      const Text('完善个人资料',
                          textAlign: TextAlign.center,
                          style: ApricotScaffold.h2Style),
                      const SizedBox(height: 14),
                    ],
                    ApricotPanel(
                        featured: true,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 21),
                        onTap: _busy ? null : _chooseAvatar,
                        child: Semantics(
                            label: '选择用户头像',
                            button: true,
                            child: Column(children: [
                              ClipOval(
                                  child: UserAvatar(
                                      avatarData: _avatarData,
                                      username: _nickname.text,
                                      size: 91)),
                              const SizedBox(height: 10),
                              if (_nickname.text.isNotEmpty) ...[
                                Text(_nickname.text,
                                    style: ApricotScaffold.h1Style),
                                const SizedBox(height: 4),
                              ],
                              const Text('点击更换头像',
                                  style: ApricotScaffold.smallStyle),
                            ]))),
                    const SizedBox(height: 12),
                    ApricotFieldBox(
                        label: '用户昵称',
                        child: TextFormField(
                            controller: _nickname,
                            onChanged: (_) => setState(() {}),
                            enabled: !_busy,
                            maxLength: 30,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                                fontSize: 15, color: ApricotScaffold.ink),
                            decoration: const InputDecoration(
                                hintText: '希望我们怎么称呼你',
                                counterText: '',
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? '请输入昵称'
                                    : null)),
                    const SizedBox(height: 12),
                    ApricotPanel(
                        child: Column(children: [
                      Container(
                          constraints: const BoxConstraints(minHeight: 56),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: const BoxDecoration(
                              border: Border(
                                  bottom:
                                      BorderSide(color: ApricotScaffold.line))),
                          child: Row(children: [
                            const Text('用户性别',
                                style: ApricotScaffold.rowTitleStyle),
                            const Spacer(),
                            for (final gender in const ['男', '女']) ...[
                              if (gender == '女') const SizedBox(width: 8),
                              ApricotChip(
                                  label: gender,
                                  selected: _gender == gender,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 8),
                                  onTap: _busy
                                      ? null
                                      : () => setState(() => _gender = gender)),
                            ],
                          ])),
                      ApricotRow(
                          title: '用户生日',
                          trailingText: birthdayText,
                          showDivider: false,
                          onTap: _busy ? null : _chooseBirthday),
                    ])),
                    const SizedBox(height: 12),
                    const Text('昵称与生日用于核对账号找回信息，请认真填写。',
                        style: ApricotScaffold.smallStyle),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!,
                          style: const TextStyle(color: ApricotScaffold.danger)),
                    ],
                  ]))),
      bottomNavigationBar: ApricotFooter(
          child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy
                      ? '正在保存…'
                      : widget.isEditing
                          ? '保存资料'
                          : '完成，开始体验')))),
    );
  }
}
