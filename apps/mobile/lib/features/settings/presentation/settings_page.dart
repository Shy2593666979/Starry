import 'package:starry/core/design/ink_style.dart';
import 'dart:async';
import 'dart:io';
import 'package:starry/core/device/region_location_service.dart';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/password_recovery_page.dart';
import 'package:starry/features/auth/presentation/user_agreement_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/settings/presentation/account_deletion_page.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

AppBar _settingsAppBar(String title, {Widget? leading}) => AppBar(
      title: Text(title),
      centerTitle: true,
      leading: leading,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    );

Future<int> latestStarryBuild(HttpClient client) async {
  final request = await client
      .headUrl(Uri.https('starry.agentchat.cloud', '/download/android'));
  request.followRedirects = false;
  final response = await request.close();
  await response.drain<void>();
  return parseStarryBuild(
      response.statusCode, response.headers.value('x-starry-build'));
}

int parseStarryBuild(int status, String? value) {
  if (status != 200 ||
      value == null ||
      !RegExp(r'^[1-9][0-9]{0,2}$').hasMatch(value)) {
    throw const FormatException('Invalid Starry release');
  }
  return int.parse(value);
}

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
  static const _build = int.fromEnvironment('STARRY_PUBLIC_BUILD');
  bool _checkingUpdate = false;

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    final client = HttpClient();
    try {
      final latest =
          await latestStarryBuild(client).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (latest <= _build) {
        showCenterToast(context, '当前已是最新版');
        return;
      }
      final download = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('发现新版本 v$latest'),
          content: const Text('将在浏览器中下载星语安装包，下载完成后请打开安装。'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('稍后再说')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('去下载')),
          ],
        ),
      );
      if (download == true && mounted) {
        await const MethodChannel('starry/device_tools')
            .invokeMethod<void>('openStarryDownload');
      }
    } on PlatformException {
      if (mounted) showCenterToast(context, '无法打开浏览器，请前往星语官网下载');
    } on Exception {
      if (mounted) showCenterToast(context, '暂时无法检查更新，请稍后重试');
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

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
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (context) => ApricotScaffold(
                appBar: _settingsAppBar('退出登录'),
                body: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 30, 18, 32),
                    children: [
                      const TodayPageHero(
                          title: '确认退出登录吗？',
                          subtitle: '退出后将无法使用当前账号的服务，需重新登录。',
                          fontSize: 33,
                          subtitleSize: 18,
                          bottom: 30),
                      TodayGlassCard(
                          radius: 24,
                          padding: const EdgeInsets.all(22),
                          child: Column(children: [
                            ClipOval(
                                child: UserAvatar(
                                    useAppFallback: true,
                                    avatarData: _profile.userAvatarData,
                                    username: _profile.username ?? '',
                                    size: 148)),
                            const SizedBox(height: 12),
                            Text(
                                _profile.username?.trim().isNotEmpty == true
                                    ? _profile.username!
                                    : '星语用户',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        TodayColors.of(context).textPrimary)),
                            const SizedBox(height: 6),
                            Text('当前登录的账号',
                                style: TextStyle(
                                    fontSize: 17,
                                    color:
                                        TodayColors.of(context).textSecondary)),
                            const SizedBox(height: 30),
                            SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('确认退出'))),
                            const SizedBox(height: 12),
                            SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: FilledButton(
                                    style: FilledButton.styleFrom(
                                        backgroundColor:
                                            TodayColors.of(context).soft,
                                        foregroundColor: TodayColors.of(context)
                                            .textPrimary),
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('取消'))),
                          ])),
                    ]),
              )),
    );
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

  void _account() => _details('账号与安全', [
        ApricotRow(
            title: '昵称',
            trailingText: _profile.username ?? '未设置',
            showChevron: false,
            minHeight: 51),
        ApricotRow(
            title: '手机号',
            trailingText: _profile.maskedPhone,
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
                      maskedPhone: _profile.maskedPhone,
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
                                  leading: inkArt('mini-pin', 26),
                                  title: '精确位置缓存',
                                  subtitle: '仅保留最新位置，最长 7 天',
                                  minHeight: 51,
                                  showChevron: false,
                                  trailing: CupertinoSwitch(
                                      value: enabled,
                                      activeTrackColor:
                                          TodayColors.of(context).toggleOn,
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
                                  activeTrackColor:
                                      TodayColors.of(context).toggleOn,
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
                          leading: inkArt('mini-shield', 26),
                          title: '隐私政策',
                          minHeight: 51,
                          showDivider: false,
                          onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                  builder: (_) => const PrivacyPolicyPage())))
                    ]))
                  ])))));

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
        ThemeMode.system => '跟随系统',
      };

  Future<void> _pickThemeMode() async {
    final c = TodayColors.of(context);
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: c.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '主题模式',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ),
            for (final mode in const [
              ThemeMode.system,
              ThemeMode.light,
              ThemeMode.dark,
            ])
              ListTile(
                title: Text(_themeModeLabel(mode),
                    style: TextStyle(color: c.textPrimary)),
                trailing: StarryThemeController.instance.value == mode
                    ? Icon(Icons.check_rounded, color: c.textPrimary)
                    : null,
                onTap: () => Navigator.pop(sheet, mode),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      StarryThemeController.instance.value = selected;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final cacheMb =
        (PaintingBinding.instance.imageCache.currentSizeBytes / 1048576)
            .toStringAsFixed(1);
    void general() => _details('通用', [
          ApricotRow(
              title: '外观设置',
              trailingText:
                  _themeModeLabel(StarryThemeController.instance.value),
              onTap: widget.onOpenAppearance ?? _pickThemeMode),
          StatefulBuilder(
              builder: (context, update) => ApricotRow(
                  title: '通话字幕',
                  showChevron: false,
                  trailing: CupertinoSwitch(
                      value: _callCaptionsEnabled,
                      activeTrackColor: c.toggleOn,
                      onChanged: (value) async {
                        final saved = _setCallCaptionsEnabled(value);
                        update(() {});
                        await saved;
                        if (context.mounted) update(() {});
                      }))),
          ApricotRow(title: '隐私设置', showDivider: false, onTap: _privacy),
        ]);
    return ApricotScaffold(
      appBar: _settingsAppBar(
        '设置',
        leading: IconButton(
          tooltip: '返回',
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
          icon: TodayIcon(
            TodaySymbol.chevronLeft,
            size: 22,
            color: c.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
          children: [
            const TodayPageHero(
                title: '星语设置',
                subtitle: '管理你的账号与应用偏好。',
                fontSize: 34,
                subtitleSize: 18,
                top: 30,
                bottom: 30),
            TodayGlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(children: [
                  ApricotRow(
                      title: '个人资料',
                      subtitle: '头像、昵称、生日等',
                      leading: ClipOval(
                          child: UserAvatar(
                              useAppFallback: true,
                              avatarData: _profile.userAvatarData,
                              username: _profile.username ?? '',
                              size: 62)),
                      onTap: _editProfile),
                  ApricotRow(
                      title: '账号与安全',
                      subtitle: '手机号、密码与账号管理',
                      leading: inkArt('mini-lock', 28),
                      onTap: _account),
                  ApricotRow(
                      title: '通用',
                      subtitle: '外观、通话、隐私设置',
                      leading: inkArt('settings', 28),
                      onTap: general),
                  ApricotRow(
                      title: '消息通知',
                      subtitle: '消息提醒、声音与横幅',
                      leading: inkArt('mini-bell', 28),
                      onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                              builder: (_) => const _NotificationSettings()))),
                  ApricotRow(
                      title: '存储空间',
                      subtitle: '清理缓存、释放空间',
                      trailingText: '$cacheMb MB',
                      leading: inkArt('mini-storage', 28),
                      onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                              builder: (_) => const _StoragePage()))),
                  if (_build > 0)
                    ApricotRow(
                      title: '检查更新',
                      subtitle: '当前版本 v$_build',
                      trailingText: _checkingUpdate ? '检查中…' : null,
                      leading: const Icon(Icons.system_update_rounded, size: 28),
                      onTap: _checkUpdate,
                    ),
                  ApricotRow(
                      title: '用户协议与隐私政策',
                      subtitle: _online == true
                          ? '服务在线'
                          : _checking
                              ? '正在检查…'
                              : '关于星语',
                      showDivider: false,
                      leading: inkArt('mini-info', 28),
                      onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                              builder: (_) => _LegalPage(
                                  online: _online == true,
                                  onRecheck: _check)))),
                ])),
            const SizedBox(height: 18),
            Center(
              child: TodayPillButton(
                label: '退出登录',
                onPressed: _confirmLogout,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalPage extends StatelessWidget {
  const _LegalPage({required this.online, required this.onRecheck});

  final bool online;
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: _settingsAppBar('用户协议与隐私政策'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          TodayPageHero(
            title: '请阅读并同意',
            top: 32,
            fontSize: 33,
            subtitleSize: 18,
            subtitle: online
                ? '在使用星语前，请先阅读并了解以下协议与政策。（版本 1.0 · 服务在线）'
                : '在使用星语前，请先阅读并了解以下协议与政策。（版本 1.0）',
            bottom: 18,
          ),
          TodayGlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                ApricotRow(
                  leading: inkArt('doc', 26),
                  title: '用户协议',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const UserAgreementPage(),
                    ),
                  ),
                ),
                ApricotRow(
                  leading: inkArt('mini-shield', 26),
                  title: '隐私政策',
                  showDivider: false,
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const PrivacyPolicyPage(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '我们将按照相关法律法规保护你的个人信息，并仅在必要范围内使用。每个人，都能成为你的搭子。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.6,
                color: c.isDark ? c.textSecondary : const Color(0xFF263E5E),
              ),
            ),
          ),
        ],
      ),
    );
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
    final c = TodayColors.of(context);
    final currentBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
    final maxBytes =
        PaintingBinding.instance.imageCache.maximumSizeBytes.clamp(1, 1 << 40);
    final ratio = (currentBytes / maxBytes).clamp(0.0, 1.0);
    final mb = (currentBytes / 1048576).toStringAsFixed(1);
    final pct = (ratio * 100).round();
    final maxMb = (maxBytes / 1048576).toStringAsFixed(0);
    return ApricotScaffold(
      appBar: _settingsAppBar('存储空间'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
        children: [
          const TodayPageHero(
            fontSize: 32,
            subtitleSize: 18,
            top: 16,
            title: '管理存储空间',
            subtitle: '清理缓存，释放更多空间。',
            bottom: 16,
          ),
          TodayGlassCard(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '容量使用',
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '$mb MB',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      ' / $maxMb MB',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: ratio > 0 ? ratio.clamp(0.06, 1.0) : 0.04,
                    minHeight: 10,
                    backgroundColor: c.soft,
                    color: c.progressFill,
                  ),
                ),
                const SizedBox(height: 14),
                ApricotRow(
                  leading: inkArt('mini-photo', 26),
                  title: '图片缓存',
                  trailingText: '$mb MB',
                  showChevron: false,
                  minHeight: 56,
                ),
                ApricotRow(
                  leading: inkArt('mini-pin', 26),
                  title: '精确位置缓存',
                  subtitle: '仅保留最新位置，最长 7 天',
                  showChevron: false,
                  showDivider: false,
                  minHeight: 56,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ApricotFooter(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: () {
              PaintingBinding.instance.imageCache.clear();
              setState(() {});
              showCenterToast(context, '图片内存缓存已清理');
            },
            child: const Text('清理图片内存缓存'),
          ),
        ),
      ),
    );
  }
}

class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();

  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_readNotifications());
  }

  static const _device = MethodChannel('starry/device_tools');
  Timer? _testTimer;
  String _testLabel = '切到桌面即发';

  Future<void> _readTestResult() async {
    try {
      final status =
          await _device.invokeMethod<String>('notificationTestResult');
      if (!mounted || status == null) return;
      setState(() => _testLabel = switch (status) {
            'pending' => '等待切换',
            'posted' => '已提交系统',
            'dnd' => '勿扰模式中',
            'off' || 'quiet' || 'muted' => '检查通知权限',
            _ => '发送失败',
          });
    } on Exception {
      // This diagnostic is Android only.
    }
  }

  String _notificationLabel = '去系统检查';
  String _permissionLabel = '去系统检查';

  Future<void> _readNotifications() async {
    try {
      final status = await _device.invokeMethod<String>('notificationStatus');
      if (mounted) {
        setState(() {
          _permissionLabel = switch (status) {
            'off' => '未开启',
            'muted' || 'quiet' || 'enabled' => '已允许',
            _ => '去系统检查'
          };
          _notificationLabel = switch (status) {
            'off' => '请先允许通知',
            'muted' => '通道已关闭',
            'quiet' => '普通提醒',
            'enabled' => '高重要性',
            _ => '去系统检查',
          };
        });
      }
    } on Exception {
      // Other platforms can still use the settings shortcut.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_readNotifications());
      unawaited(_readTestResult());
    }
  }

  @override
  void dispose() {
    _testTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _testNotification() async {
    try {
      final ok = await _device.invokeMethod<bool>('testNotification');
      if (!mounted) return;
      if (ok == true) {
        setState(() => _testLabel = '等待切换');
        _testTimer?.cancel();
        _testTimer = Timer(const Duration(milliseconds: 5300), _readTestResult);
        showCenterToast(context, '现在返回桌面即可测试，留在本页则 5 秒后发送');
      } else {
        showCenterToast(context, '请先允许通知并开启悬浮提醒');
        await _notifications();
      }
    } on Exception {
      if (mounted) showCenterToast(context, '当前设备无法测试通知');
    }
  }

  Future<void> _openBackgroundSettings() async {
    try {
      await _device.invokeMethod<void>('openBackgroundSettings');
    } on Exception {
      if (mounted) showCenterToast(context, '请在手机设置中打开星语的应用详情');
    }
  }

  Future<void> _notifications({bool app = false}) async {
    try {
      await const MethodChannel('starry/device_tools').invokeMethod<void>(
          app ? 'openAppNotifications' : 'openNotificationSettings');
    } on PlatformException catch (_) {
      if (mounted) showCenterToast(context, '暂时无法打开系统通知设置');
    } on MissingPluginException catch (_) {
      if (mounted) showCenterToast(context, '请在系统设置中管理星语通知');
    }
  }

  @override
  Widget build(BuildContext context) => ApricotScaffold(
        appBar: _settingsAppBar('消息通知'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
          children: [
            const TodayPageHero(
              fontSize: 32,
              subtitleSize: 18,
              top: 16,
              title: '消息通知设置',
              subtitle: '接收星语的消息提醒，不错过重要内容。',
              bottom: 16,
            ),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(children: [
                ApricotRow(
                  leading: inkArt('mini-bell', 26),
                  title: '系统通知',
                  trailingText: _permissionLabel,
                  minHeight: 58,
                  onTap: () => _notifications(app: true),
                ),
                ApricotRow(
                  leading: inkArt('mini-bubble', 26),
                  title: '消息提醒',
                  subtitle: '点此检查系统横幅开关',
                  trailingText: _notificationLabel,
                  showDivider: false,
                  minHeight: 58,
                  onTap: _notifications,
                ),
              ]),
            ),
            const SizedBox(height: 16),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(children: [
                ApricotRow(
                  leading: inkArt('mini-mail', 26),
                  title: '测试悬浮通知',
                  trailingText: _testLabel,
                  showDivider: false,
                  subtitle: '返回桌面或等待 5 秒',
                  minHeight: 58,
                  onTap: _testNotification,
                ),
              ]),
            ),
            const SizedBox(height: 16),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(children: [
                ApricotRow(
                  leading: inkArt('mini-info', 26),
                  title: '后台收不到消息？',
                  subtitle: '在应用详情中允许后台运行和后台联网，检查省电限制。',
                  minHeight: 58,
                  showDivider: false,
                  onTap: _openBackgroundSettings,
                ),
              ]),
            ),
          ],
        ),
      );
}
