import 'package:starry/features/chat/presentation/widgets/report_card.dart';
import 'package:starry/features/chat/presentation/widgets/route_card.dart';
import 'package:starry/features/chat/presentation/widgets/place_card.dart';
import 'package:starry/features/chat/presentation/widgets/music_card.dart';
import 'package:starry/features/stickers/chat_emoji.dart';
import 'package:starry/features/chat/presentation/widgets/chat_typing_hint.dart';
import 'package:starry/features/chat/presentation/widgets/local_message_view.dart';
import 'package:starry/core/design/chat_scene.dart';
import 'package:starry/features/chat/presentation/widgets/reply_images.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:starry/features/stickers/sticker.dart';
import 'package:starry/features/stickers/sticker_widgets.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:flutter/material.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/features/chat/presentation/widgets/companion_moment_card.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.assistantRole,
    this.imageUrlBuilder,
    this.showAvatar = true,
    this.imageAccessToken,
    this.onAvatarTap,
    this.onAvatarLongPress,
    this.contentOverride,
    super.key,
  });

  final ChatMessage message;
  final bool showAvatar;
  final String? assistantRole;
  final String Function(String imageId)? imageUrlBuilder;
  final String? imageAccessToken;
  final VoidCallback? onAvatarTap, onAvatarLongPress;
  final Widget? contentOverride;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final defaultStyle = AppearanceScope.of(context).bubble == 'mint';
    final c = TodayColors.of(context);
    final bubbleTextColor =
        defaultStyle ? ChatScene.messageInk(c, isUser) : ChatScene.ink;
    final parts = !isUser &&
            (contentOverride == null ||
                routeMarkerPattern.hasMatch(message.content)) &&
            message.imageId == null &&
            message.imageBytes == null
        ? splitReplyImages(message.content)
        : const <ReplyPart>[];
    if (parts.length > 1 && parts.any((part) => part.isMedia)) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        if (contentOverride != null)
          MessageBubble(
              message: message.copyWith(
                  content: message.content.replaceAll(routeMarkerPattern, '')),
              contentOverride: contentOverride,
              assistantRole: assistantRole,
              showAvatar: showAvatar,
              onAvatarTap: onAvatarTap,
              onAvatarLongPress: onAvatarLongPress),
        for (var i = 0; i < parts.length; i++)
          if (contentOverride == null || parts[i].isMedia)
            MessageBubble(
                message: message.copyWith(
                    id: '${message.id}:photo-part:$i',
                    content: parts[i].value,
                    status: i == parts.length - 1
                        ? message.status
                        : ChatMessageStatus.completed),
                assistantRole: assistantRole,
                showAvatar: showAvatar,
                onAvatarTap: onAvatarTap,
                onAvatarLongPress: onAvatarLongPress,
                imageUrlBuilder: imageUrlBuilder,
                imageAccessToken: imageAccessToken),
      ]);
    }
    final legacy = ChatSticker.parse(message.content);
    final route = parts.firstOrNull?.routeId;
    final sticker = parts.firstOrNull?.isMusic == true
        ? Flexible(child: MusicCard(parts.first.value))
        : route != null
            ? Flexible(
                child: parts.first.isReport
                    ? ReportCard(
                        key: ValueKey(route),
                        id: route,
                        token: imageAccessToken)
                    : parts.first.isPlace
                        ? PlaceCard(
                            key: ValueKey(route),
                            id: route,
                            token: imageAccessToken)
                        : RouteCard(
                            key: ValueKey(route),
                            id: route,
                            token: imageAccessToken))
            : legacy != null
                ? StickerMessageView(legacy)
                : contentOverride == null &&
                        message.imageId == null &&
                        message.imageBytes == null
                    ? EmojiText.bare(message.content)
                    : null;
    if (sticker != null) {
      return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isUser) ...[
                      ChatPortrait(
                          key: ValueKey('chat-message-avatar-${message.id}'),
                          onTap: onAvatarTap,
                          onLongPress: onAvatarLongPress,
                          size: AppearanceScope.messageAvatarSize(context),
                          child: TodayCircleAvatar(
                              role: message.assistantRole ?? assistantRole,
                              size:
                                  AppearanceScope.messageAvatarSize(context))),
                      SizedBox(width: defaultStyle ? 8 : 6)
                    ],
                    sticker,
                  ])));
    }

    final bubble = ConstrainedBox(
        constraints: ChatMessageSurface.constraintsFor(context),
        child: ChatMessageSurface(
          isUser: isUser,
          isMedia: message.imageBytes != null || message.imageId != null,
          child: contentOverride ??
              (message.content.isEmpty
                  ? const TypingDots()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (message.imageBytes != null)
                          _MemoryChatImage(bytes: message.imageBytes!)
                        else if (message.imageId != null &&
                            imageUrlBuilder != null)
                          _ChatImage(
                            url: imageUrlBuilder!(message.imageId!),
                            accessToken: imageAccessToken,
                          ),
                        if (isUser &&
                            CompanionMomentCard.matches(message.content))
                          CompanionMomentCard(content: message.content)
                        else if ((message.imageId == null &&
                                message.imageBytes == null) ||
                            message.content != '[图片]')
                          EmojiText.message(
                            message.content,
                            style: ChatScene.messageText.copyWith(
                                color: bubbleTextColor,
                                height: defaultStyle ? null : 1.4),
                          ),
                        if (message.status ==
                            ChatMessageStatus.interrupted) ...[
                          const SizedBox(height: 5),
                          Text(
                            '已中断',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    )),
        ));

    final content = parts.any((part) => part.isImage)
        ? ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: math.min(
                    defaultStyle ? 274.0 : 261.0,
                    MediaQuery.sizeOf(context).width *
                        (defaultStyle ? .70 : .72))),
            child: ReplyImages(
                parts: parts,
                textBuilder: (text) => ChatMessageSurface(
                    isUser: false,
                    child: EmojiText.message(text,
                        style: ChatScene.messageText.copyWith(
                            color: bubbleTextColor,
                            height: defaultStyle ? null : 1.4)))))
        : bubble;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(
            top: defaultStyle
                ? 0
                : showAvatar
                    ? 5
                    : 1,
            bottom: defaultStyle ? 12 : 4),
        child: isUser
            ? content
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.only(right: defaultStyle ? 8 : 6),
                    child: showAvatar || defaultStyle
                        ? GestureDetector(
                            key: ValueKey('chat-message-avatar-${message.id}'),
                            onTap: onAvatarTap,
                            onLongPress: onAvatarLongPress,
                            child: TodayCircleAvatar(
                              role: message.assistantRole ?? assistantRole,
                              size: AppearanceScope.messageAvatarSize(context),
                            ),
                          )
                        : const SizedBox.square(dimension: 36),
                  ),
                  Flexible(child: VoiceBar.decorate(contentOverride, content)),
                ],
              ),
      ),
    );
  }
}

class ChatMessageSurface extends StatelessWidget {
  const ChatMessageSurface({
    required this.isUser,
    this.isMedia = false,
    required this.child,
    super.key,
  });

  final bool isUser, isMedia;
  final Widget child;

  static BoxConstraints constraintsFor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return BoxConstraints(
        maxWidth: AppearanceScope.of(context).bubble == 'mint'
            ? math.min(274.0, width * .70)
            : math.min(560.0, width * .8));
  }

  @override
  Widget build(BuildContext context) => isMedia
      ? child
      : BubbleSurface(
          isUser: isUser,
          padding: AppearanceScope.of(context).bubble == 'mint'
              ? const EdgeInsets.symmetric(horizontal: 11, vertical: 9)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: child);
}

class CallRecordTile extends StatelessWidget {
  const CallRecordTile({
    required this.message,
    this.assistantRole,
    this.onAvatarTap,
    this.onAvatarLongPress,
    super.key,
  });

  final ChatMessage message;
  final String? assistantRole;
  final VoidCallback? onAvatarTap, onAvatarLongPress;

  @override
  Widget build(BuildContext context) {
    final c = AppearanceScope.skin(context).id == 'mint'
        ? TodayColors.of(context)
        : TodayColors.light;
    final duration = Duration(seconds: message.callDurationSeconds ?? 0);
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    final isUser = message.role == ChatRole.user;
    final status = message.callStatus;
    final failed = status == 'failed';
    final statusLabel = switch (status) {
      'rejected' => '已拒绝',
      'missed' => '未接来电',
      'failed' => '通话异常结束',
      _ => '通话已结束',
    };
    final bubble = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: BubbleSurface(
          isUser: isUser,
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed || status == 'rejected' || status == 'missed'
                    ? Icons.call_end_rounded
                    : Icons.call_rounded,
                size: 23,
                color: c.bubbleText,
              ),
              const SizedBox(width: 10),
              Flexible(
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '语音通话',
                    style: TextStyle(
                      color: c.bubbleText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$statusLabel  $minutes:$seconds',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )),
            ],
          ),
        ));
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: isUser
            ? bubble
            : Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChatPortrait(
                        key: ValueKey('chat-message-avatar-${message.id}'),
                        onTap: onAvatarTap,
                        onLongPress: onAvatarLongPress,
                        size: AppearanceScope.messageAvatarSize(context),
                        child: TodayCircleAvatar(
                            role: message.assistantRole ?? assistantRole,
                            size: AppearanceScope.messageAvatarSize(context))),
                  ),
                  Flexible(child: bubble),
                ],
              ),
      ),
    );
  }
}

class _ChatImage extends StatelessWidget {
  const _ChatImage({required this.url, this.accessToken});

  final String url;
  final String? accessToken;

  Map<String, String>? get _headers =>
      accessToken == null ? null : {'Authorization': 'Bearer $accessToken'};

  @override
  Widget build(BuildContext context) => ChatPhoto(
      cacheKey: url, imageProvider: NetworkImage(url, headers: _headers));
}

class _MemoryChatImage extends StatelessWidget {
  const _MemoryChatImage({required this.bytes});
  final Uint8List bytes;
  @override
  Widget build(BuildContext context) => ChatPhoto(
      cacheKey: 'local-photo-${identityHashCode(bytes)}',
      imageProvider: MemoryImage(bytes));
}

class AssistantTypingBubble extends StatelessWidget {
  const AssistantTypingBubble({required this.assistantRole, super.key});

  final String? assistantRole;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChatPortrait(
                  size: AppearanceScope.messageAvatarSize(context),
                  child: TodayCircleAvatar(
                      role: assistantRole,
                      size: AppearanceScope.messageAvatarSize(context))),
            ),
            BubbleSurface(
              isUser: false,
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
              child: const TypingDots(),
            ),
          ],
        ),
      ),
    );
  }
}
