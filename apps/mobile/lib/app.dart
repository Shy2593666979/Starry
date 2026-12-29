import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:starry/features/stickers/sticker_widgets.dart';
import 'package:starry/core/widgets/startup_reveal.dart';
import 'dart:async';

import 'package:starry/core/config/app_config.dart';
import 'package:starry/core/device/device_tool_executor.dart';
import 'package:starry/core/preferences/call_preferences_store.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/push/push_registration_service.dart';
import 'package:starry/features/app_shell.dart';
import 'package:starry/features/auth/data/auth_token_store.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/auth_page.dart';
import 'package:starry/features/auth/presentation/user_setup_page.dart';
import 'package:starry/features/auth/presentation/companion_selection_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/data/local_chat_store.dart';
import 'package:starry/features/chat/data/companion_reminders.dart';
import 'package:starry/features/chat/presentation/chat_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:starry/core/role_avatar_store.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class StarryApp extends StatefulWidget {
  const StarryApp({this.tokenStore, super.key});

  final TokenStore? tokenStore;

  @override
  State<StarryApp> createState() => _StarryAppState();
}

class _StarryAppState extends State<StarryApp> with WidgetsBindingObserver {
  late final AppConfig _config;
  late final HttpApiGateway _gateway;
  late final ChatController _controller;
  late final LocalChatStore _localChatStore;
  late final TokenStore _tokenStore;
  late final PushRegistrationService _pushRegistration;
  late final CallPreferencesStore _callPreferencesStore;
  bool _sessionResolved = false;
  String? _restoreError;
  bool _callCaptionsEnabled = false;
  UserProfile? _profile;
  Timer? _engagementTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _config = AppConfig.fromEnvironment();
    _gateway = HttpApiGateway(config: _config);
    _localChatStore = AndroidLocalChatStore();
    _controller = ChatController(
      gateway: _gateway,
      deviceActions: _gateway,
      deviceToolExecutor: AndroidDeviceToolExecutor(),
      localStore: _localChatStore,
      remoteHistory: _gateway,
      engagement: _gateway,
    );
    _tokenStore = widget.tokenStore ?? AuthTokenStore();
    _callPreferencesStore = CallPreferencesStore();
    _pushRegistration = PushRegistrationService(
      gateway: _gateway,
    );
    unawaited(_pushRegistration.initialize());
    unawaited(_loadCallPreferences());
    unawaited(_restoreSession());
    _engagementTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_controller.refreshEngagement()),
    );
  }

  Future<void> _loadCallPreferences() async {
    final enabled = await _callPreferencesStore.readCaptionsEnabled();
    if (mounted) setState(() => _callCaptionsEnabled = enabled);
  }

  Future<void> _setCallCaptionsEnabled(bool enabled) async {
    final previous = _callCaptionsEnabled;
    if (mounted) setState(() => _callCaptionsEnabled = enabled);
    try {
      await _callPreferencesStore.writeCaptionsEnabled(enabled);
    } on Exception {
      if (mounted) setState(() => _callCaptionsEnabled = previous);
      rethrow;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _gateway.resumeConnections();
      _pushRegistration.resume();
      unawaited(_controller.syncActiveConversation());
      unawaited(_controller.refreshEngagement());
    }
  }

  Future<void> _restoreSession() async {
    if (_sessionResolved) {
      setState(() {
        _sessionResolved = false;
        _restoreError = null;
      });
    }
    try {
      final token = await _tokenStore.read();
      if (token == null || !mounted) return;
      _gateway.accessToken = token;
      final UserProfile profile;
      try {
        profile = await _gateway.getProfile();
      } on ApiException catch (error) {
        if (error.statusCode != 401) rethrow;
        _gateway.accessToken = null;
        await _tokenStore.clear();
        return;
      }
      if (!mounted) return;
      await _bindProfile(profile);
    } on Exception catch (error) {
      _gateway.accessToken = null;
      _restoreError = authFailureMessage(error);
    } finally {
      if (mounted) setState(() => _sessionResolved = true);
    }
  }

  Future<void> _bindProfile(UserProfile profile) async {
    _controller.setAssistantRole(profile.role);
    await _controller.bindAccount(profile.id, waitForSync: false);
    if (!mounted) return;
    if (profile.onboardingComplete &&
        profile.birthday != null &&
        profile.companionSelectionComplete) {
      unawaited(_pushRegistration.activate());
    }
    setState(() => _profile = profile);
  }

  Future<void> _onAuthenticated(AuthResult result) async {
    await _tokenStore.write(result.accessToken);
    if (!mounted) return;
    _gateway.accessToken = result.accessToken;
    await _bindProfile(result.user);
  }

  Future<void> _logout() async {
    ChatMapCache.clear();
    await _controller.stopSpeech();
    try {
      await CompanionReminders().cancelAll();
    } catch (_) {
      _controller.deactivateSpeech();
    }
    await _pushRegistration.deactivate();
    try {
      await _gateway.logout();
    } on Exception {
      // Local logout must still succeed when the server is unavailable.
    }
    await _tokenStore.clear();
    _gateway.accessToken = null;
    _controller.unbindUser();
    if (mounted) {
      setState(() {
        _profile = null;
      });
    }
  }

  Future<void> _onProfileSaved(UserProfile updated) async {
    _controller.setAssistantRole(updated.role);
    setState(() {
      _profile = updated;
    });
    if (updated.companionSelectionComplete) await _pushRegistration.activate();
  }

  Future<void> _accountDeleted() async {
    final userId = _profile?.id;
    _controller.unbindUser();
    try {
      if (userId != null) {
        await const MethodChannel('starry/local_chat')
            .invokeMethod<void>('deleteAccountData', {'user_id': userId});
      }
    } on PlatformException {
      debugPrint('账号已注销，本机缓存清理失败，请清除应用数据');
    } finally {
      RoleAvatarStore.clear();
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await _logout();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engagementTimer?.cancel();
    _pushRegistration.dispose();
    _gateway.close();
    unawaited(_localChatStore.close());
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: StarryThemeController.instance,
      builder: (context, themeMode, _) => MaterialApp(
        title: '星语',
        builder: (context, child) {
          final c = TodayColors.of(context);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: c.systemOverlayStyle,
            child: StickerScope(
                gateway: _gateway, child: child ?? const SizedBox.shrink()),
          );
        },
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        debugShowCheckedModeBanner: false,
        theme: buildStarryTheme(),
        darkTheme: buildStarryDarkTheme(),
        themeMode: themeMode,
        home: StartupReveal(builder: _buildHome),
      ),
    );
  }

  Widget _buildHome(VoidCallback onReady) {
    if (!_sessionResolved) {
      return const TodayBackdrop(
          child: Center(child: CircularProgressIndicator()));
    }
    final profile = _profile;
    if (profile == null ||
        !profile.onboardingComplete ||
        profile.birthday == null ||
        !profile.companionSelectionComplete) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onReady();
      });
    }
    if (_restoreError case final String message) {
      return TodayBackdrop(
          child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                  child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(message, textAlign: TextAlign.center),
                        const SizedBox(height: 18),
                        FilledButton(
                            onPressed: _restoreSession,
                            child: const Text('重新连接')),
                        TextButton(
                            onPressed: () =>
                                setState(() => _restoreError = null),
                            child: const Text('使用其他账号登录')),
                      ])))));
    }
    if (profile == null) {
      return AuthPage(
        key: const ValueKey('auth'),
        gateway: _gateway,
        onAuthenticated: _onAuthenticated,
      );
    }
    if (!profile.onboardingComplete || profile.birthday == null) {
      return UserSetupPage(
        key: const ValueKey('profile-setup'),
        gateway: _gateway,
        profile: profile,
        onSaved: _onProfileSaved,
      );
    }
    if (!profile.companionSelectionComplete) {
      return CompanionSelectionPage(
        key: ValueKey("companion-selection-${profile.id}"),
        gateway: _gateway,
        onComplete: _onProfileSaved,
      );
    }
    return AppShell(
      onReady: onReady,
      key: const ValueKey('app'),
      chatController: _controller,
      gateway: _gateway,
      profile: profile,
      callCaptionsEnabled: _callCaptionsEnabled,
      onCallCaptionsChanged: _setCallCaptionsEnabled,
      onProfileSaved: _onProfileSaved,
      onLogout: _logout,
      onAccountDeleted: _accountDeleted,
    );
  }
}
