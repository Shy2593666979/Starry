import 'dart:async';
import 'package:bingo/core/device/region_location_service.dart';

import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/bingo_confirm_dialog.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/auth/presentation/password_recovery_page.dart';
import 'package:bingo/features/auth/presentation/user_agreement_page.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/settings/presentation/account_deletion_page.dart';
import 'package:bingo/shared/widgets/user_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

AppBar _settingsAppBar(String title, {Widget? leading}) => AppBar(
      title: Text(title),
      centerTitle: true,
      leading: leading,
      backgroundColor: Colors.transparent,
      foregroundColor: ApricotScaffold.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: ApricotScaffold.ink),
    );

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.gateway,
    required this.profile,
    required this.callCaptionsEnabled,
    required this.onCallCaptionsChanged,
    required this.onEditProfile,
    required this.onLogout,
    this.onOpenAppearance,
    this.onBack,
    this.onAccountDeleted,
    super.key,
  });

  final ServerGateway gateway;
  final UserProfile profile;
  final bool callCaptionsEnabled;
  final Future<void> Function(bool enabled) onCallCaptionsChanged;
  final Future<UserProfile?> Function(UserProfile profile) onEditProfile;
  final VoidCallback onLogout;
  final VoidCallback? onBack;
  final VoidCallback? onOpenAppearance;
  final Future<void> Function()? onAccountDeleted;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _checking = false;
  bool? _online;
  late bool _callCaptionsEnabled;
  late UserProfile _profile;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _callCaptionsEnabled = widget.callCaptionsEnabled;
    unawaited(_check());
  }

  Future<void> _setCallCaptionsEnabled(bool enabled) async {
    setState(() => _callCaptionsEnabled = enabled);
    try {
      await widget.onCallCaptionsChanged(enabled);
    } on Exception {
      if (mounted) setState(() => _callCaptionsEnabled = !enabled);
    }
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    final online = await widget.gateway.checkHealth();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _online = online;
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showBingoConfirmDialog(context,
        title: '退出登录？',
        message: '退出后需要重新登录才能继续使用 Bingo。',
        confirmLabel: '退出登录',
        icon: Icons.logout_rounded);
    if (confirmed == true && mounted) widget.onLogout();
  }

  Future<void> _editProfile() async {
    final profile = await widget.onEditProfile(_profile);
    if (mounted && profile != null) setState(() => _profile = profile);
  }

  void _details(String title, List<Widget> rows) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => ApricotScaffold(
              appBar: _settingsAppBar(title),
              body: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [ApricotPanel(child: Column(children: rows))]))));

  Future<void> _notifications() async {
    try {
      await const MethodChannel('bingo/device_tools')
          .invokeMethod<void>('openNotificationSettings');
    } on PlatformException catch (_) {
      if (mounted) showCenterToast(context, '暂时无法打开系统通知设置');
    } on MissingPluginException catch (_) {
      if (mounted) showCenterToast(context, '请在系统设置中管理Bingo通知');
    }
  }

  void _account() => _details('账号与安全', [
        ApricotRow(
            title: '昵称',
            trailingText: _profile.username ?? '未设置',
            showChevron: false,
            minHeight: 51),
        ApricotRow(
            title: '手机号',
            trailingText: _profile.phone,
            showChevron: false,
            minHeight: 51,
            showDivider: widget.gateway is AccountGateway ||
                (widget.gateway is AccountDeletionGateway &&
                    widget.onAccountDeleted != null)),
        if (widget.gateway is AccountGateway)
          ApricotRow(
              title: '修改密码',
              minHeight: 51,
              showDivider: widget.gateway is AccountDeletionGateway &&
                  widget.onAccountDeleted != null,
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => PasswordRecoveryPage(
                      gateway: widget.gateway as AccountGateway,
                      onPasswordChanged: widget.onLogout)))),
        if (widget.gateway is AccountDeletionGateway &&
            widget.onAccountDeleted != null)
          ApricotRow(
              title: '注销账号',
              minHeight: 51,
              showDivider: false,
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => AccountDeletionPage(
                      gateway: widget.gateway as AccountDeletionGateway,
                      onDeleted: widget.onAccountDeleted!))))
      ]);

  bool _changingLocation = false;

  Future<void> _changeLocation(
      BuildContext context, StateSetter update, bool enabled) async {
    final api = widget.gateway;
    if (api is! HttpApiGateway || _changingLocation) return;
    _changingLocation = true;
    const service = RegionLocationService();
    final id = widget.profile.id;
    try {
      if (!enabled) {
        await service.setPreciseCache(id, false);
        await api.clearCurrentRegion();
        await service.didClear(id);
      } else {
        if (!await service.confirmCache(context) || !mounted) return;
        final result = await service.preciseFix(id, retry: true);
        if (!mounted || widget.profile.id != id) return;
        if (result.denied) {
          await api.clearCurrentRegion();
          if (context.mounted) showCenterToast(context, '请在系统设置中允许精确定位');
          return;
        }
        await service.setPreciseCache(id, true);
        if (result.fix != null && mounted && widget.profile.id == id) {
          await api.saveCurrentRegion(result.fix!);
        } else if (context.mounted) {
          showCenterToast(context, '暂未定位，下次进入应用时重试');
        }
      }
    } on Exception {
      if (context.mounted) showCenterToast(context, '位置同步失败，请联网后重试');
    } finally {
      _changingLocation = false;
      if (context.mounted) update(() {});
    }
  }

  void _privacy() => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => StatefulBuilder(
          builder: (context, update) => ApricotScaffold(
              appBar: _settingsAppBar('隐私设置'),
              body: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    ApricotPanel(
                        child: Column(children: [
                      if (widget.gateway is HttpApiGateway)
                        FutureBuilder<bool?>(
                            future: const RegionLocationService()
                                .preciseCache(widget.profile.id),
                            builder: (context, snapshot) {
                              final enabled = snapshot.data == true;
                              return ApricotRow(
                                  title: '精确位置缓存',
                                  subtitle: '仅保留最新位置，最长 7 天',
                                  minHeight: 51,
                                  showChevron: false,
                                  trailing: CupertinoSwitch(
                                      value: enabled,
                                      activeTrackColor: ApricotScaffold.accent,
                                      onChanged: (value) => _changeLocation(
                                          context, update, value)),
                                  onTap: () => _changeLocation(
                                      context, update, !enabled));
                            }),
                      ApricotRow(
                          title: '通话字幕',
                          subtitle: '在通话中显示双方的实时字幕',
                          minHeight: 51,
                          showChevron: false,
                          trailing: Transform.scale(
                              scale: 0.82,
                              alignment: Alignment.centerRight,
                              child: CupertinoSwitch(
                                  value: _callCaptionsEnabled,
                                  activeTrackColor: ApricotScaffold.accent,
                                  onChanged: (v) async {
                                    await _setCallCaptionsEnabled(v);
                                    if (context.mounted) update(() {});
                                  })),
                          onTap: () async {
                            await _setCallCaptionsEnabled(
                                !_callCaptionsEnabled);
                            if (context.mounted) update(() {});
                          }),
                      ApricotRow(
                          title: '隐私政策',
                          minHeight: 51,
                          showDivider: false,
                          onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                  builder: (_) => const PrivacyPolicyPage())))
                    ]))
                  ])))));

  @override
  Widget build(BuildContext context) {
    final cacheMb =
        (PaintingBinding.instance.imageCache.currentSizeBytes / 1048576)
            .toStringAsFixed(1);
    return ApricotScaffold(
        appBar: _settingsAppBar('设置',
            leading: IconButton(
                tooltip: '返回',
                onPressed:
                    widget.onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.chevron_left_rounded, size: 28))),
        body: SafeArea(
            top: false,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  ApricotPanel(
                      featured: true,
                      padding: const EdgeInsets.all(14),
                      onTap: _editProfile,
                      child: Row(children: [
                        ClipOval(
                            child: UserAvatar(
                                avatarData: _profile.userAvatarData,
                                username: _profile.username ?? '',
                                size: 91)),
                        const SizedBox(width: 16),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(_profile.username ?? '我的账号',
                                  style: ApricotScaffold.h1Style),
                              const SizedBox(height: 4),
                              const Text('点击修改个人资料',
                                  style: ApricotScaffold.smallStyle)
                            ]))
                      ])),
                  const SizedBox(height: 12),
                  ApricotPanel(
                      child: Column(children: [
                    ApricotRow(title: '账号与安全', minHeight: 51, onTap: _account),
                    ApricotRow(
                        title: '个人资料',
                        minHeight: 51,
                        showDivider: false,
                        onTap: _editProfile),
                  ])),
                  const ApricotLabel('通用'),
                  ApricotPanel(
                      child: Column(children: [
                    ApricotRow(
                        title: '通话字幕',
                        minHeight: 51,
                        showChevron: false,
                        trailing: Transform.scale(
                            scale: 0.82,
                            alignment: Alignment.centerRight,
                            child: CupertinoSwitch(
                                value: _callCaptionsEnabled,
                                activeTrackColor: ApricotScaffold.accent,
                                onChanged: _setCallCaptionsEnabled)),
                        onTap: () =>
                            _setCallCaptionsEnabled(!_callCaptionsEnabled)),
                    if (widget.onOpenAppearance != null)
                      ApricotRow(
                          title: '聊天外观',
                          minHeight: 51,
                          onTap: widget.onOpenAppearance),
                    ApricotRow(
                        title: '系统通知',
                        trailingText: '已开启',
                        minHeight: 51,
                        onTap: _notifications),
                    ApricotRow(title: '隐私设置', minHeight: 51, onTap: _privacy),
                    ApricotRow(
                        title: '存储空间',
                        trailingText: '$cacheMb MB',
                        minHeight: 51,
                        showDivider: false,
                        onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                                builder: (_) => const _StoragePage()))),
                  ])),
                  const SizedBox(height: 12),
                  ApricotPanel(
                      child: Column(children: [
                    ApricotRow(
                        title: '关于 Bingo',
                        trailingText: _online == true
                            ? '服务在线'
                            : _checking
                                ? '正在检查…'
                                : null,
                        minHeight: 51,
                        onTap: () => _details('关于 Bingo', [
                              const ApricotRow(
                                  title: 'Bingo',
                                  trailingText: '版本 1.0',
                                  showChevron: false,
                                  minHeight: 51),
                              ApricotRow(
                                  title: '连接状态',
                                  trailingText:
                                      _online == true ? '服务在线' : '点击重新检查',
                                  showDivider: false,
                                  minHeight: 51,
                                  onTap: _check)
                            ])),
                    ApricotRow(
                        title: '用户协议',
                        minHeight: 51,
                        onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                                builder: (_) => const UserAgreementPage()))),
                    ApricotRow(
                        title: '隐私政策',
                        minHeight: 51,
                        showDivider: false,
                        onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                                builder: (_) => const PrivacyPolicyPage()))),
                  ])),
                  const SizedBox(height: 20),
                  Center(
                      child: TextButton(
                          onPressed: _confirmLogout,
                          child: const Text('退出登录',
                              style: ApricotScaffold.emStyle))),
                  const SizedBox(height: 8),
                  const Center(
                      child: Text('Bingo 版本 1.0',
                          style: ApricotScaffold.smallStyle)),
                ])));
  }
}

class _StoragePage extends StatefulWidget {
  const _StoragePage();
  @override
  State<_StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<_StoragePage> {
  @override
  Widget build(BuildContext context) {
    final currentBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
    final maxBytes =
        PaintingBinding.instance.imageCache.maximumSizeBytes.clamp(1, 1 << 40);
    final mb = (currentBytes / 1048576).toStringAsFixed(1);
    return ApricotScaffold(
        appBar: _settingsAppBar('存储空间'),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              ApricotPanel(
                  featured: true,
                  padding: const EdgeInsets.symmetric(vertical: 21),
                  child: Column(children: [
                    SizedBox.square(
                        dimension: 158,
                        child: Stack(alignment: Alignment.center, children: [
                          Positioned.fill(
                              child: CircularProgressIndicator(
                                  value: currentBytes / maxBytes,
                                  color: ApricotScaffold.accent,
                                  backgroundColor: const Color(0xFFF6E6DA),
                                  strokeWidth: 7)),
                          Text('$mb MB',
                              style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF412B21)))
                        ])),
                    const SizedBox(height: 12),
                    const Text('本地缓存', style: ApricotScaffold.smallStyle)
                  ])),
              const SizedBox(height: 12),
              ApricotPanel(
                  child: Column(children: [
                ApricotRow(
                    title: '图片缓存',
                    trailingText: '$mb MB',
                    showChevron: false,
                    minHeight: 54),
                const ApricotRow(
                    title: '云端数据',
                    subtitle: '聊天记录、社区分享和上传的表情保存在服务器',
                    showChevron: false,
                    minHeight: 54),
                const ApricotRow(
                    title: '本机数据',
                    subtitle: '聊天外观设置、照片背景和图片缓存保存在当前设备',
                    showChevron: false,
                    showDivider: false,
                    minHeight: 54),
              ])),
              const SizedBox(height: 10),
              const Text('清理缓存后，查看图片和播放音频时需要重新加载。聊天记录、背景照片和表情不会被删除。',
                  style: ApricotScaffold.paragraphStyle),
            ]),
        bottomNavigationBar: ApricotFooter(
            child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: () {
                      PaintingBinding.instance.imageCache.clear();
                      setState(() {});
                      showCenterToast(context, '图片内存缓存已清理');
                    },
                    child: const Text('清理图片内存缓存')))));
  }
}
