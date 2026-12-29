import 'package:starry/features/chat/presentation/widgets/chat_page_layout.dart';
export 'package:starry/features/chat/presentation/widgets/chat_page_layout.dart'
    show ChatPageHeader;
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/features/chat/presentation/agreement_page.dart';
import 'package:starry/features/chat/presentation/widgets/voice_playback_queue.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:starry/features/chat/presentation/widgets/chat_viewport_resize.dart';
import 'package:starry/features/chat/presentation/widgets/local_message_view.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/features/chat/presentation/chat_info_page.dart';
import 'dart:async';
import 'package:starry/features/chat/presentation/widgets/message_time_divider.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';

import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/chat/models/moment_completion.dart';
import 'package:starry/features/chat/presentation/chat_controller.dart';
import 'package:starry/features/chat/presentation/chat_starters.dart';
import 'package:starry/features/chat/presentation/companion_moment_page.dart';
import 'package:starry/features/chat/presentation/widgets/device_action_card.dart';
import 'package:starry/features/chat/presentation/widgets/message_bubble.dart';
import 'package:starry/features/chat/presentation/widgets/message_input.dart';
import 'package:starry/features/chat/presentation/widgets/chat_typing_hint.dart';
import 'package:flutter/material.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/features/chat/models/chat_location.dart';
import 'package:starry/features/chat/presentation/widgets/location_card.dart';

// Android may deliver the camera result before the chat resumes. Allow all
// lifecycle observers (including the speech controller) to run before sending.
Future<void> waitForChatImageResume() async {
  final binding = WidgetsBinding.instance;
  if (binding.lifecycleState == null ||
      binding.lifecycleState == AppLifecycleState.resumed) {
    return;
  }
  final ready = Completer<void>();
  final listener = AppLifecycleListener(onStateChange: (state) {
    if ((state == AppLifecycleState.resumed ||
            state == AppLifecycleState.detached) &&
        !ready.isCompleted) {
      ready.complete();
    }
  });
  try {
    await ready.future;
  } finally {
    listener.dispose();
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    this.appearanceStore,
    this.appearanceRoleId,
    required this.controller,
    required this.assistantName,
    required this.assistantRole,
    required this.speechGateway,
    required this.onStartCall,
    required this.onIncomingCall,
    this.onPickGallery,
    this.onTakePhoto,
    this.onLocation,
    this.locationMapUrlBuilder,
    this.userAvatarData,
    this.imageUrlBuilder,
    this.imageAccessToken,
    required this.onOpenSettings,
    this.onBack,
    this.infoGateway,
    this.partner,
    this.onEditPartner,
    this.onOpenRoleDetails,
    super.key,
  });

  final AppearanceStore? appearanceStore;
  final String? appearanceRoleId;
  final ChatController controller;
  final String assistantName;
  final String? assistantRole;
  final SpeechGateway speechGateway;
  final VoidCallback onStartCall;
  final Future<void> Function(IncomingCallInvitation invitation) onIncomingCall;
  final VoidCallback? onPickGallery;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onLocation;
  final String Function(ChatLocation)? locationMapUrlBuilder;
  final String? userAvatarData;
  final String Function(String imageId)? imageUrlBuilder;
  final String? imageAccessToken;
  final VoidCallback onOpenSettings;
  final VoidCallback? onBack;
  final ChatInfoGateway? infoGateway;
  final ValueListenable<RoleOption>? partner;
  final Future<void> Function(BuildContext)? onEditPartner;
  final VoidCallback? onOpenRoleDetails;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  late final _voiceQueue = VoicePlaybackQueue(
      timeline: () => widget.controller.timelineItems.map((m) =>
          m is ChatMessage && m.role == ChatRole.assistant
              ? (m.voiceClip?['id'] as String?)
              : null));
  final _inputKey = GlobalKey<MessageInputState>();
  int _lastTimelineLength = 0;
  int _lastRecommendationsLength = 0;
  String? _lastMessageContent;
  bool _lastBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.controller.activateSpeech());
    widget.controller.setAssistantRole(widget.assistantRole);
    widget.controller.addListener(_onChanged);
    widget.appearanceStore?.addListener(_onAppearanceChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onChanged();
      _jumpToBottom();
    });
  }

  void _onAppearanceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appearanceStore != widget.appearanceStore) {
      oldWidget.appearanceStore?.removeListener(_onAppearanceChanged);
      widget.appearanceStore?.addListener(_onAppearanceChanged);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
    if (oldWidget.assistantRole != widget.assistantRole ||
        oldWidget.controller != widget.controller) {
      _voiceQueue.stop();
      widget.controller.setAssistantRole(widget.assistantRole);
    }
  }

  @override
  void dispose() {
    _voiceQueue.dispose();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.deactivateSpeech();
    widget.controller.removeListener(_onChanged);
    widget.appearanceStore?.removeListener(_onAppearanceChanged);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.activateSpeech());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.controller.deactivateSpeech();
    }
  }

  Widget _chatInfo() {
    final partner = widget.partner;
    if (partner == null) return _infoFor(null);
    return ValueListenableBuilder<RoleOption>(
        valueListenable: partner, builder: (_, role, __) => _infoFor(role));
  }

  ChatInfoPage _infoFor(RoleOption? role) => ChatInfoPage(
      userAvatarData: widget.userAvatarData,
      controller: widget.controller,
      partnerName: role?.displayName ?? widget.assistantName,
      partnerRole: role?.name ?? widget.assistantRole,
      onEdit: widget.onEditPartner,
      gateway: widget.infoGateway,
      appearanceStore: widget.appearanceStore,
      roleId: widget.appearanceRoleId,
      imageUrlBuilder: widget.imageUrlBuilder,
      imageAccessToken: widget.imageAccessToken);

  Future<void> _openMoment(CompanionMoment kind) async {
    await widget.controller.stopSpeech();
    if (!mounted) return;
    if (kind == CompanionMoment.promise) {
      final id = widget.controller.conversationId;
      if (id == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请等待会话加载完成')));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => AgreementPage(
              partner: widget.assistantName,
              request: (action, data) =>
                  widget.controller.agreements(id, action, data))));
      return;
    }
    final route = MaterialPageRoute<MomentCompletion>(
        builder: (_) => CompanionMomentPage(
            kind: kind,
            controller: widget.controller,
            partnerName: widget.assistantName,
            partnerRole: widget.assistantRole));
    final completion = await Navigator.of(context).push(route);
    await route.completed;
    if (!mounted ||
        completion == null ||
        widget.controller.userId != completion.userId ||
        widget.controller.conversationId != completion.conversationId) {
      return;
    }
    await widget.controller.sendMomentSummary(
        completion.feature, completion.summary, completion.sessionId);
  }

  void _startCall() {
    unawaited(widget.controller.stopSpeech());
    widget.onStartCall();
  }

  void _insertPartnerName() =>
      _inputKey.currentState?.insertText('${widget.assistantName} ');

  void _onChanged() {
    if (!mounted) return;
    final controller = widget.controller;
    final lastContent = controller.messages.lastOrNull?.content;
    final recommendationDockChanged =
        controller.recommendations.length != _lastRecommendationsLength;
    final nearBottom = _scrollController.hasClients &&
        _scrollController.position.extentAfter < 48;
    final shouldScroll =
        controller.timelineItems.length != _lastTimelineLength ||
            lastContent != _lastMessageContent ||
            controller.isBusy != _lastBusy ||
            (recommendationDockChanged && nearBottom);
    _lastTimelineLength = controller.timelineItems.length;
    _lastMessageContent = lastContent;
    _lastBusy = controller.isBusy;
    _lastRecommendationsLength = controller.recommendations.length;
    final incomingCall = widget.controller.takeIncomingCall();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (incomingCall != null && mounted) {
        unawaited(widget.onIncomingCall(incomingCall));
      }
      if (mounted && shouldScroll && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _jumpToBottom() {
    if (!mounted || !_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    // A lazily built long list can refine its extent after the first layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final showRecommendations =
        !controller.isBusy && controller.recommendations.isNotEmpty;
    final recommendationItems = showRecommendations
        ? controller.recommendations
        : controller.timelineItems.isEmpty && !controller.isBusy
            ? chatStartersForRole(widget.assistantRole)
            : const <String>[];
    final appearance =
        widget.appearanceStore?.effective(widget.appearanceRoleId) ??
            const ChatAppearance();
    final colors = TodayColors.of(context).forChat();
    final ink = !colors.isDark &&
        appearance.background == 'mint' &&
        appearance.bubble == 'mint';
    return TodayChatScope(
        child: AppearanceScope(
            value: appearance,
            child: Theme(
              data: chatPageTheme(context, appearance, ink),
              child: Scaffold(
                resizeToAvoidBottomInset: false,
                backgroundColor: Colors.transparent,
                body: Builder(builder: (_) {
                  final content = SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        ChatPageHeader(
                          handDrawn: ink,
                          onNameTap: widget.onOpenRoleDetails,
                          onNameLongPress: _insertPartnerName,
                          assistantName: widget.assistantName,
                          onBack: widget.onBack,
                          hasError: controller.errorMessage != null,
                          onInfo: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(builder: (_) => _chatInfo())),
                        ),
                        if (controller.speechError case final message?)
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Text(message,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: StarryPalette.muted))),
                        if (controller.errorMessage case final message?)
                          Container(
                            margin: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(children: [
                              const Icon(Icons.error_outline_rounded),
                              const SizedBox(width: 10),
                              Expanded(child: Text(message)),
                              IconButton(
                                onPressed: controller.dismissError,
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ]),
                          ),
                        Expanded(
                          child: ChatViewportResize(
                              key: const ValueKey('chat-message-viewport'),
                              controller: _scrollController,
                              child: Stack(children: [
                                Positioned.fill(
                                    child:
                                        controller.timelineItems.isEmpty &&
                                                !controller.isWaitingForReply
                                            ? EmptyChat(
                                                onAvatarTap:
                                                    widget.onOpenRoleDetails,
                                                onAvatarLongPress:
                                                    _insertPartnerName,
                                                avatar: TodayCircleAvatar(
                                                    role: widget.assistantRole,
                                                    size: 88))
                                            : ListView.builder(
                                                controller: _scrollController,
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        12, 4, 12, 14),
                                                itemCount: controller
                                                        .timelineItems.length +
                                                    (controller
                                                            .isWaitingForReply
                                                        ? 1
                                                        : 0),
                                                itemBuilder: (context, index) {
                                                  if (index ==
                                                      controller.timelineItems
                                                          .length) {
                                                    return ChatTypingHint(
                                                        onAvatarTap: widget
                                                            .onOpenRoleDetails,
                                                        onAvatarLongPress:
                                                            _insertPartnerName,
                                                        name: widget
                                                            .assistantName,
                                                        role: widget
                                                            .assistantRole);
                                                  }
                                                  final item = controller
                                                      .timelineItems[index];
                                                  if (item
                                                      case final ChatMessage
                                                          message) {
                                                    final showTime =
                                                        _shouldShowTime(
                                                      controller.timelineItems,
                                                      index,
                                                    );
                                                    return LocalMessageView(
                                                        queue: _voiceQueue,
                                                        key: ValueKey(
                                                            'local-view-${message.id}'),
                                                        account:
                                                            controller.userId ??
                                                                'local',
                                                        messageKey: message
                                                                    .voiceClip ==
                                                                null
                                                            ? 'message:${message.id}'
                                                            : 'clip:${message.voiceClip!['id']}',
                                                        voiceClip:
                                                            message.voiceClip,
                                                        loadVoiceClip:
                                                            controller
                                                                .loadVoiceClip,
                                                        text: message.content,
                                                        isUser: message.role ==
                                                            ChatRole.user,
                                                        beforePlayback:
                                                            controller
                                                                .stopSpeech,
                                                        builder:
                                                            (voice) => Column(
                                                                  mainAxisSize:
                                                                      MainAxisSize
                                                                          .min,
                                                                  children: [
                                                                    if (showTime)
                                                                      MessageTimeDivider(
                                                                        value: message
                                                                            .createdAt!,
                                                                      ),
                                                                    if (message
                                                                            .type ==
                                                                        ChatMessageType
                                                                            .call)
                                                                      CallRecordTile(
                                                                        onAvatarTap:
                                                                            widget.onOpenRoleDetails,
                                                                        onAvatarLongPress:
                                                                            _insertPartnerName,
                                                                        message:
                                                                            message,
                                                                        assistantRole:
                                                                            widget.assistantRole,
                                                                      )
                                                                    else if (message
                                                                            .location !=
                                                                        null)
                                                                      Padding(
                                                                          padding: const EdgeInsets
                                                                              .symmetric(
                                                                              vertical:
                                                                                  8),
                                                                          child: Row(
                                                                              mainAxisAlignment: message.role == ChatRole.user ? MainAxisAlignment.end : MainAxisAlignment.start,
                                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                                              children: [
                                                                                if (message.role != ChatRole.user) ...[
                                                                                  ChatPortrait(key: ValueKey('chat-message-avatar-${message.id}'), size: AppearanceScope.messageAvatarSize(context), onTap: widget.onOpenRoleDetails, onLongPress: _insertPartnerName, child: TodayCircleAvatar(role: message.assistantRole ?? widget.assistantRole, size: AppearanceScope.messageAvatarSize(context))),
                                                                                  const SizedBox(width: 9),
                                                                                ],
                                                                                Flexible(child: LocationCard(isUser: message.role == ChatRole.user, location: message.location!, mapUrl: message.location!.hasCoordinates ? widget.locationMapUrlBuilder?.call(message.location!) : null, accessToken: widget.imageAccessToken)),
                                                                              ]))
                                                                    else
                                                                      MessageBubble(
                                                                        contentOverride:
                                                                            voice,
                                                                        onAvatarTap:
                                                                            widget.onOpenRoleDetails,
                                                                        onAvatarLongPress:
                                                                            _insertPartnerName,
                                                                        message:
                                                                            message,
                                                                        showAvatar: !_continuesAssistant(
                                                                            controller.timelineItems,
                                                                            index),
                                                                        assistantRole:
                                                                            widget.assistantRole,
                                                                        imageUrlBuilder:
                                                                            widget.imageUrlBuilder,
                                                                        imageAccessToken:
                                                                            widget.imageAccessToken,
                                                                      ),
                                                                  ],
                                                                ));
                                                  }
                                                  if (item
                                                      case final DeviceAction
                                                          action) {
                                                    return DeviceActionCard(
                                                      onAvatarTap: widget
                                                          .onOpenRoleDetails,
                                                      onAvatarLongPress:
                                                          _insertPartnerName,
                                                      key: ValueKey(
                                                          'device-action-${action.id}'),
                                                      action: action,
                                                      assistantRole:
                                                          widget.assistantRole,
                                                      onApprove: () => controller
                                                          .approveDeviceAction(
                                                              action),
                                                      onReject: () => controller
                                                          .rejectDeviceAction(
                                                              action),
                                                    );
                                                  }
                                                  return const SizedBox
                                                      .shrink();
                                                },
                                              )),
                              ])),
                        ),
                        if (recommendationItems.isNotEmpty)
                          Padding(
                              key: const ValueKey('chat-recommendations-dock'),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: _RecommendationRows(
                                  items: recommendationItems,
                                  onSelected: showRecommendations
                                      ? controller.sendRecommendation
                                      : controller.send)),
                        MessageInput(
                          handDrawn: true,
                          key: _inputKey,
                          reserveKeyboardSpace: true,
                          initialVoiceMode: false,
                          referenceStyle: true,
                          hintText: '和${widget.assistantName}说点什么…',
                          enabled: true,
                          onSend: controller.send,
                          onVoiceSend: controller.sendVoice,
                          speechGateway: widget.speechGateway,
                          onCall: _startCall,
                          onMoment: _openMoment,
                          onGallery: widget.onPickGallery,
                          onCamera: widget.onTakePhoto,
                          onLocation: widget.onLocation,
                        ),
                      ],
                    ),
                  );
                  return ink
                      ? PaperBackdrop(child: content)
                      : ChatWallpaper(value: appearance, child: content);
                }),
              ),
            )));
  }

  bool _continuesAssistant(List<Object> items, int index) {
    if (index == 0) return false;
    final current = items[index], previous = items[index - 1];
    if (current is! ChatMessage ||
        previous is! ChatMessage ||
        current.role != ChatRole.assistant ||
        previous.role != ChatRole.assistant ||
        current.type != ChatMessageType.chat ||
        previous.type != ChatMessageType.chat ||
        current.location != null ||
        previous.location != null ||
        current.assistantRole != previous.assistantRole ||
        current.createdAt == null ||
        previous.createdAt == null) {
      return false;
    }
    final gap = current.createdAt!.difference(previous.createdAt!);
    return !gap.isNegative && gap <= const Duration(minutes: 2);
  }

  bool _shouldShowTime(List<Object> items, int index) {
    final current = items[index];
    if (current is! ChatMessage || current.createdAt == null) return false;
    for (var previousIndex = index - 1; previousIndex >= 0; previousIndex--) {
      final previous = items[previousIndex];
      if (previous is! ChatMessage) continue;
      final previousTime = previous.createdAt;
      if (previousTime == null) return true;
      return current.createdAt!.difference(previousTime) >
          const Duration(minutes: 10);
    }
    return true;
  }
}

class _RecommendationRows extends StatelessWidget {
  const _RecommendationRows({
    required this.items,
    required this.onSelected,
  });

  final List<String> items;
  final ValueChanged<String> onSelected;
  static const _questionRadius = BorderRadius.all(Radius.circular(10));

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Material(
                    color: c.cardPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: _questionRadius,
                        side: BorderSide(color: c.cardBorder)),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onSelected(item),
                      borderRadius: _questionRadius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Text(item,
                            maxLines: 1,
                            style:
                                TextStyle(fontSize: 12, color: c.textPrimary)),
                      ),
                    ),
                  ),
                ),
            ])));
  }
}
