import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';

class ChatPageHeader extends StatelessWidget {
  const ChatPageHeader(
      {super.key,
      this.handDrawn = false,
      this.group = false,
      required this.assistantName,
      required this.hasError,
      this.onBack,
      this.onNameTap,
      this.onNameLongPress,
      required this.onInfo});
  final String assistantName;
  final bool hasError;
  final bool handDrawn, group;
  final VoidCallback? onBack;
  final VoidCallback? onInfo;
  final VoidCallback? onNameTap, onNameLongPress;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final height = (scaler.scale(19) * 1.25 +
            (hasError ? scaler.scale(13) * 1.3 + 2 : 0) +
            20)
        .clamp(56.0, double.infinity);
    return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: SizedBox(
            height: height,
            child: Stack(alignment: Alignment.center, children: [
              Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: IconButton(
                      onPressed: onBack ?? () => Navigator.maybePop(context),
                      tooltip: group ? '返回' : '返回角色',
                      icon: TodayIcon(TodaySymbol.chevronLeft,
                          size: 22, color: c.textPrimary))),
              Positioned(
                  left: 56,
                  right: 56,
                  child: Semantics(
                      label: group ? '群聊信息' : 'AI搭子详情',
                      button: true,
                      child: GestureDetector(
                          key: const ValueKey('chat-header-title'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onNameTap,
                          onLongPress: onNameLongPress,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Builder(builder: (_) {
                                  final title = Text(assistantName,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 19,
                                          height: 1.25,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0,
                                          color: c.textPrimary));
                                  return handDrawn ? InkTitle(title) : title;
                                }),
                                if (hasError) ...[
                                  const SizedBox(height: 1),
                                  Text('连接异常',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12,
                                          height: 1.25,
                                          fontWeight: FontWeight.w400,
                                          letterSpacing: 0,
                                          color: c.textSecondary)),
                                ],
                              ],
                            ),
                          )))),
              Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: IconButton(
                      onPressed: onInfo,
                      tooltip: group ? '群聊信息' : '聊天信息',
                      icon: TodayIcon(TodaySymbol.more,
                          size: 22, color: c.textPrimary))),
            ])));
  }
}

class EmptyChat extends StatelessWidget {
  const EmptyChat(
      {super.key,
      required this.avatar,
      this.onAvatarTap,
      this.onAvatarLongPress});
  final VoidCallback? onAvatarTap, onAvatarLongPress;

  final Widget avatar;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: const Alignment(0, -.15),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              key: const ValueKey('empty-chat-avatar'),
              dimension: 104,
              child: Center(
                child: ChatPortrait(
                    size: 88,
                    onTap: onAvatarTap,
                    onLongPress: onAvatarLongPress,
                    child: avatar),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '今天想聊点什么？',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

ThemeData chatPageTheme(
    BuildContext context, ChatAppearance appearance, bool ink) {
  final colors = TodayColors.of(context).forChat();
  final skin = ChatSkin.find(appearance.bubble);
  final baseTheme = buildMintTheme(context);
  return baseTheme.copyWith(
      extensions: [
        ...baseTheme.extensions.values.where((e) => e is! TodayColors),
        ink
            ? colors.copyWith(
                bubbleUser: const Color(0xd9b4d3ff),
                bubbleAgent: const Color(0xeafffdff))
            : colors,
      ],
      colorScheme: baseTheme.colorScheme
          .copyWith(primary: skin.accent, primaryContainer: skin.user));
}
