import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/role_editor_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/birthday_picker_sheet.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    required this.gateway,
    required this.profile,
    required this.onSaved,
    this.onCancel,
    this.showRoleSelector = true,
    super.key,
  });

  final AuthGateway gateway;
  final UserProfile profile;
  final ValueChanged<UserProfile> onSaved;
  final VoidCallback? onCancel;
  final bool showRoleSelector;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _assistantNameController;
  ProfileOptions? _options;
  String? _role;
  String? _roleId;
  String? _personality;
  String? _error;
  bool _saving = false;
  DateTime? _birthday;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.profile.username);
    _birthday = DateTime.tryParse(widget.profile.birthday ?? '');
    _assistantNameController =
        TextEditingController(text: widget.profile.assistantName ?? '星语');
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    try {
      final options = await widget.gateway.getProfileOptions();
      if (!mounted) return;
      setState(() {
        _options = options;
        final selected = options.roleDetails
            .where((role) => role.id == (_roleId ?? widget.profile.roleId));
        _role = selected.isNotEmpty
            ? selected.first.name
            : options.roles.contains(_role ?? widget.profile.role)
                ? (_role ?? widget.profile.role)
                : (options.roles.isNotEmpty ? options.roles.first : null);
        _roleId = options.roleDetails
            .where((role) => role.name == _role)
            .firstOrNull
            ?.id;
        _personality = options.personalities
                .contains(_personality ?? widget.profile.personality)
            ? (_personality ?? widget.profile.personality)
            : (options.personalities.isNotEmpty
                ? options.personalities.first
                : null);
        _error = null;
      });
    } on Exception {
      if (mounted) setState(() => _error = '无法加载助手选项，请重试');
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (widget.gateway is AccountGateway &&
        _birthday == null &&
        widget.profile.birthday == null) {
      showCenterToast(context, '请设置生日，用于核对找回信息');
      return;
    }
    final role = _role;
    final personality = _personality;
    if (role == null || personality == null) {
      setState(() => _error = '请先选择人物关系和说话风格');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var profile = await widget.gateway.updateProfile(
        username: _usernameController.text.trim(),
        assistantName: _assistantNameController.text.trim(),
        personality: personality,
        role: _roleId ?? role,
      );
      if (widget.profile.birthday == null &&
          _birthday != null &&
          widget.gateway is AccountGateway) {
        await (widget.gateway as AccountGateway).setupRecovery(_birthday!);
        if (!mounted) return;
        profile = await widget.gateway.getProfile();
      }
      if (mounted) widget.onSaved(profile);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = '保存失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _requiredName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return '此项不能为空';
    if (name.length > 30) return '最多输入 30 个字符';
    return null;
  }

  Future<void> _editRole([RoleOption? role]) async {
    final gateway = widget.gateway;
    if (gateway is! RoleGateway) return;
    final saved = await Navigator.of(context).push<RoleOption>(
      MaterialPageRoute(
        builder: (_) => RoleEditorPage(
          gateway: gateway as RoleGateway,
          roles: _options!.roleDetails,
          role: role,
        ),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      _role = saved.name;
      _roleId = saved.id;
    }
    await _loadOptions();
    if (!mounted) return;
    if (role != null &&
        widget.profile.roleId == role.id &&
        !_options!.roleDetails.any((item) => item.id == role.id)) {
      final profile = await widget.gateway.getProfile();
      if (mounted) widget.onSaved(profile);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _assistantNameController.dispose();
    super.dispose();
  }

  String _birthdayLabel() {
    if (_birthday == null) return '首次设置，用于找回验证';
    final m = _birthday!.month.toString().padLeft(2, '0');
    final d = _birthday!.day.toString().padLeft(2, '0');
    return '$m 月 $d 日';
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final options = _options;
    return PopScope(
      canPop: widget.onCancel == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onCancel?.call();
      },
      child: ApricotScaffold(
        appBar: AppBar(
          title: const Text('个性化设置'),
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: widget.onCancel == null
              ? null
              : IconButton(
                  onPressed: widget.onCancel,
                  icon: TodayIcon(
                    TodaySymbol.chevronLeft,
                    size: 20,
                    color: c.textPrimary,
                  ),
                ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
            children: [
              const TodayPageHero(
                  title: '让星语更懂你',
                  subtitle: '这些设置可以随时修改。',
                  fontSize: 33,
                  subtitleSize: 18,
                  top: 16,
                  bottom: 24),
              TodayGlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Column(
                  children: [
                    _InlineTextRow(
                      label: '你的昵称',
                      controller: _usernameController,
                      validator: _requiredName,
                      textInputAction: TextInputAction.next,
                      showDivider: widget.gateway is AccountGateway,
                    ),
                    if (widget.gateway is AccountGateway)
                      ApricotRow(
                        title: '你的生日',
                        trailingText: _birthdayLabel(),
                        showDivider: false,
                        onTap: widget.profile.birthday != null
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
                      ),
                  ],
                ),
              ),
              const ApricotLabel('助手角色'),
              if (options == null && _error == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (options != null)
                TodayGlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  child: Column(
                    children: [
                      _InlineTextRow(
                        label: '助手名称',
                        leading: TodayCircleAvatar(
                          role: _role ?? widget.profile.role ?? '女朋友',
                          size: 58,
                        ),
                        controller: _assistantNameController,
                        validator: _requiredName,
                        textInputAction: TextInputAction.done,
                      ),
                      if (widget.showRoleSelector)
                        _ExpandableRow(
                          key: ValueKey('role-$_role'),
                          label: '人物关系',
                          value: _role,
                          options: options.roles,
                          roleDetails: options.roleDetails,
                          onCreate:
                              widget.gateway is RoleGateway ? _editRole : null,
                          onEdit:
                              widget.gateway is RoleGateway ? _editRole : null,
                          onSelected: (value) => setState(() {
                            _role = value;
                            _roleId = options.roleDetails
                                .where((role) => role.name == value)
                                .firstOrNull
                                ?.id;
                          }),
                        ),
                      _ExpandableRow(
                        key: ValueKey('personality-$_personality'),
                        label: '说话风格',
                        value: _personality,
                        options: options.personalities,
                        showDivider: false,
                        onSelected: (value) =>
                            setState(() => _personality = value),
                      ),
                    ],
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.danger, fontSize: 13),
                ),
                if (options == null)
                  TextButton(onPressed: _loadOptions, child: const Text('重试')),
              ],
            ],
          ),
        ),
        bottomNavigationBar: ApricotFooter(
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _saving || options == null ? null : _save,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('保存并继续'),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineTextRow extends StatelessWidget {
  const _InlineTextRow({
    required this.label,
    required this.controller,
    required this.validator,
    required this.textInputAction,
    this.leading,
    this.showDivider = true,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final TextInputAction textInputAction;
  final Widget? leading;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.divider, width: 1)),
            )
          : null,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 10),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              controller: controller,
              validator: validator,
              textAlign: TextAlign.right,
              textInputAction: textInputAction,
              maxLength: 31,
              buildCounter: (_,
                      {required currentLength,
                      required isFocused,
                      maxLength}) =>
                  null,
              style: ApricotScaffold.rowValueStyle
                  .copyWith(color: c.textSecondary),
              decoration: const InputDecoration(
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TodayIcon(TodaySymbol.chevronRight, size: 21, color: c.textPrimary),
        ],
      ),
    );
  }
}

class _ExpandableRow extends StatefulWidget {
  const _ExpandableRow({
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
    this.roleDetails = const [],
    this.onCreate,
    this.onEdit,
    this.showDivider = true,
    super.key,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onSelected;
  final List<RoleOption> roleDetails;
  final VoidCallback? onCreate;
  final ValueChanged<RoleOption>? onEdit;
  final bool showDivider;

  @override
  State<_ExpandableRow> createState() => _ExpandableRowState();
}

class _ExpandableRowState extends State<_ExpandableRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Container(
      decoration: widget.showDivider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.divider, width: 1)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.value ?? '请选择',
                        textAlign: TextAlign.right,
                        style: ApricotScaffold.rowValueStyle
                            .copyWith(color: c.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TodayIcon(
                      TodaySymbol.chevronRight,
                      size: 21,
                      color: c.textPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 4),
            for (final option in widget.options)
              InkWell(
                onTap: () {
                  setState(() => _expanded = false);
                  widget.onSelected(option);
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                  child: Row(
                    children: [
                      if (widget.roleDetails.isNotEmpty) ...[
                        AssistantAvatar(
                          role: option,
                          size: 32,
                          backgroundColor: c.avatarBg,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          option,
                          style: TextStyle(
                            fontSize: 15,
                            color: option == widget.value
                                ? c.accent
                                : c.textPrimary,
                            fontWeight: option == widget.value
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (option == widget.value)
                        TodayIcon(
                          TodaySymbol.check,
                          size: 18,
                          color: c.accent,
                        ),
                      if (widget.onEdit != null &&
                          widget.roleDetails.any(
                            (role) => role.name == option && !role.builtin,
                          ))
                        IconButton(
                          tooltip: '编辑$option',
                          icon: sketchIcon('pencil', 22),
                          color: c.accent,
                          onPressed: () => widget.onEdit!(
                            widget.roleDetails
                                .firstWhere((role) => role.name == option),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            if (widget.onCreate != null) ...[
              Divider(height: 1, color: c.divider),
              TextButton.icon(
                onPressed: widget.onCreate,
                icon: sketchIcon('add', 26),
                label: const Text('创建新角色'),
              ),
            ],
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}
