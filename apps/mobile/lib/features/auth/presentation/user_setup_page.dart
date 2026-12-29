import 'dart:convert';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/avatar_crop_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/birthday_picker_sheet.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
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
  static const _device = MethodChannel('starry/device_tools');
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
          builder: (_) => AvatarCropPage(image: picked['bytes'] as Uint8List),
        ),
      );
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
        avatarData: _avatarData,
      );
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

  String _formatBirthday() {
    if (_birthday == null) return '请选择生日';
    final m = _birthday!.month.toString().padLeft(2, '0');
    final d = _birthday!.day.toString().padLeft(2, '0');
    return '${_birthday!.year} 年 $m 月 $d 日';
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final birthdayText = _formatBirthday();
    return ApricotScaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? '个人资料' : '星语'),
        centerTitle: true,
        automaticallyImplyLeading: widget.isEditing,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
          children: [
            if (!widget.isEditing)
              const TodayPageHero(
                title: '完善个人资料',
                subtitle: '补充信息，让星语更懂你。',
                top: 31,
                fontSize: 35,
                subtitleSize: 20.5,
                bottom: 31,
              ),
            if (widget.isEditing) ...[
              GestureDetector(
                onTap: _busy ? null : _chooseAvatar,
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  label: '选择用户头像',
                  button: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 10, 6, 18),
                    child: Column(
                      children: [
                        ClipOval(
                            child: UserAvatar(
                                avatarData: _avatarData,
                                username: _nickname.text,
                                size: 156)),
                        const SizedBox(height: 12),
                        Text(
                          _nickname.text.isNotEmpty ? _nickname.text : '未设置昵称',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '完善资料，让星语更懂你。',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: c.isDark
                                ? c.textSecondary
                                : const Color(0xFF263E5E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            TodayGlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(children: [
                  ApricotRow(
                      title: '头像',
                      minHeight: widget.isEditing ? 80 : 124,
                      onTap: _busy ? null : _chooseAvatar,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        ClipOval(
                            child: UserAvatar(
                                avatarData: _avatarData,
                                username: _nickname.text,
                                size: widget.isEditing ? 58 : 104)),
                        const SizedBox(width: 10),
                        TodayIcon(TodaySymbol.chevronRight,
                            size: 21, color: c.textPrimary)
                      ])),
                  Row(children: [
                    Text('昵称',
                        style: ApricotScaffold.rowTitleStyle
                            .copyWith(color: c.textPrimary)),
                    const SizedBox(width: 14),
                    Expanded(
                        child: TextFormField(
                            controller: _nickname,
                            enabled: !_busy,
                            textAlign: TextAlign.right,
                            maxLength: 30,
                            onChanged: (_) => setState(() {}),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? '请输入昵称' : null,
                            style: ApricotScaffold.rowValueStyle
                                .copyWith(color: c.textSecondary),
                            decoration: const InputDecoration(
                                filled: false,
                                counterText: '',
                                hintText: '请输入昵称',
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 18),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none))),
                    const SizedBox(width: 6),
                    TodayIcon(TodaySymbol.chevronRight,
                        size: 21, color: c.textPrimary)
                  ]),
                  Divider(height: 1, color: c.divider),
                  ApricotRow(
                      title: '生日',
                      minHeight: 64,
                      trailingText: _birthday == null
                          ? birthdayText
                          : birthdayText.split('年 ').last,
                      onTap: _busy ? null : _chooseBirthday),
                  ApricotRow(
                      title: '性别',
                      minHeight: 64,
                      showDivider: widget.isEditing,
                      trailingText: _gender ?? '请选择',
                      onTap: _busy
                          ? null
                          : () async {
                              final choice = await showModalBottomSheet<String>(
                                  context: context,
                                  builder: (ctx) => SafeArea(
                                          child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                            for (final value in ['女', '男'])
                                              ListTile(
                                                  title: Text(value,
                                                      textAlign:
                                                          TextAlign.center),
                                                  onTap: () =>
                                                      Navigator.pop(ctx, value))
                                          ])));
                              if (mounted && choice != null) {
                                setState(() => _gender = choice);
                              }
                            }),
                  if (widget.isEditing && widget.profile.phone.isNotEmpty)
                    ApricotRow(
                        title: '手机',
                        trailingText: widget.profile.maskedPhone,
                        showDivider: false),
                ])),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: c.danger, fontSize: 13)),
            ],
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
                onPressed: _busy ? null : _save,
                child: Text(
                  _busy
                      ? '正在保存…'
                      : widget.isEditing
                          ? '保存资料'
                          : '保存',
                ),
              ),
            )),
      ),
    );
  }
}
