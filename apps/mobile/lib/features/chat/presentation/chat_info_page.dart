import 'package:starry/core/design/ink_style.dart';
import 'package:starry/shared/widgets/chat_record_row.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'dart:async';

import 'package:starry/core/appearance/appearance_page.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/chat/presentation/chat_controller.dart';
import 'package:starry/features/chat/presentation/companion_records_page.dart';
import 'package:starry/features/chat/presentation/widgets/message_bubble.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ChatInfoPage extends StatefulWidget {
  const ChatInfoPage(
      {required this.controller,
      required this.partnerName,
      required this.partnerRole,
      this.gateway,
      this.onEdit,
      this.appearanceStore,
      this.roleId,
      this.userAvatarData,
      this.imageUrlBuilder,
      this.imageAccessToken,
      super.key});
  final ChatController controller;
  final String partnerName;
  final Future<void> Function(BuildContext)? onEdit;
  final String? partnerRole, roleId, userAvatarData;
  final ChatInfoGateway? gateway;
  final AppearanceStore? appearanceStore;
  final String Function(String)? imageUrlBuilder;
  final String? imageAccessToken;

  @override
  State<ChatInfoPage> createState() => _ChatInfoPageState();
}

class _ChatInfoPageState extends State<ChatInfoPage> {
  ChatSettings _settings = const ChatSettings();
  bool _loading = true, _saving = false, _failed = false, _clearing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  bool _editing = false;

  Future<void> _edit() async {
    if (_editing) return;
    setState(() => _editing = true);
    try {
      await widget.onEdit!(context);
    } on Exception {
      if (mounted) showCenterToast(context, '搭子资料加载失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final id = widget.controller.conversationId;
      if (widget.gateway != null && id != null) {
        final settings = await widget.gateway!.getChatSettings(id);
        if (mounted) setState(() => _settings = settings);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool? muted, bool? pinned}) async {
    final id = widget.controller.conversationId;
    if (id == null || widget.gateway == null) return;
    setState(() => _saving = true);
    try {
      final settings = await widget.gateway!
          .updateChatSettings(id, muted: muted, pinned: pinned);
      if (mounted) setState(() => _settings = settings);
    } catch (_) {
      if (mounted) showCenterToast(context, '设置未能保存，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _appearance(int tab) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => AppearancePage(
              store: widget.appearanceStore!,
              roleId: widget.roleId,
              partnerName: widget.partnerName,
              initialTab: tab)));

  Future<void> _clear() async {
    if (widget.controller.isBusy) {
      showCenterToast(context, '请等当前回复结束后再清空');
      return;
    }
    final confirmed = await showStarryConfirmDialog(context,
        title: '清空聊天记录',
        compact: true,
        message: '确定要清空与${widget.partnerName}的所有聊天记录吗？清空后无法恢复。',
        confirmLabel: '清空记录',
        destructive: true);
    if (confirmed != true || !mounted) return;
    setState(() => _clearing = true);
    try {
      await widget.controller.clearHistory(widget.gateway!);
      if (mounted) showCenterToast(context, '聊天记录已清空');
    } on ApiException catch (error) {
      if (mounted) showCenterToast(context, error.message);
    } catch (_) {
      if (mounted) showCenterToast(context, '清空失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final canSave = !_loading &&
        !_failed &&
        !_saving &&
        widget.gateway != null &&
        widget.controller.conversationId != null;
    return PopScope(
      canPop: !_clearing && !_saving,
      child: ApricotScaffold(
        appBar: _appBar(context, '聊天信息'),
        body: AbsorbPointer(
          absorbing: _clearing,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
            children: [
              GestureDetector(
                onTap: widget.onEdit == null || _editing ? null : _edit,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 12, 6, 16),
                  child: Column(
                    children: [
                      TodayCircleAvatar(role: widget.partnerRole, size: 128),
                      const SizedBox(height: 8),
                      Text(
                        widget.partnerName,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _group(context, [
                _toggle(
                  context,
                  '置顶聊天',
                  _settings.pinned,
                  canSave ? (value) => _save(pinned: value) : null,
                  c.toggleOn,
                ),
                _toggle(
                  context,
                  '消息免打扰',
                  _settings.muted,
                  canSave ? (value) => _save(muted: value) : null,
                  c.toggleOn,
                ),
              ]),
              _group(context, [
                _row(
                  context,
                  '查找聊天记录',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ChatSearchPage(info: widget),
                    ),
                  ),
                ),
              ]),
              _group(context, [
                ListenableBuilder(
                  listenable: widget.controller,
                  builder: (context, child) => _toggle(
                    context,
                    '开启声音',
                    widget.controller.readAloudEnabled,
                    (value) => widget.controller.setReadAloud(value),
                    c.toggleOn,
                  ),
                ),
                if (widget.onEdit != null)
                  _row(
                    context,
                    '编辑搭子',
                    onTap: _editing ? null : _edit,
                    trailing: _editing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                  ),
                if (widget.controller.userId != null)
                  _row(
                    context,
                    '陪伴记录',
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => CompanionRecordsPage(
                          partnerName: widget.partnerName,
                          partnerRole: widget.partnerRole,
                          userId: widget.controller.userId!,
                          conversationId: widget.controller.conversationId,
                        ),
                      ),
                    ),
                  ),
                if (widget.appearanceStore != null)
                  _row(context, '聊天外观', onTap: () => _appearance(2)),
              ]),
              if (_failed)
                TextButton(
                  onPressed: _load,
                  child: const Text('设置读取失败，点击重试'),
                ),
              if (widget.gateway != null)
                _group(context, [
                  InkWell(
                    onTap: _clearing ? null : _clear,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 59),
                      padding: const EdgeInsets.symmetric(horizontal: 17),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _clearing ? '正在清空…' : '清空聊天记录',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: c.danger,
                        ),
                      ),
                    ),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

AppBar _appBar(BuildContext context, String title) {
  final c = TodayColors.of(context);
  return AppBar(
    backgroundColor: Colors.transparent,
    foregroundColor: c.textPrimary,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: true,
    toolbarHeight: 66,
    title: Text(
      title,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: c.textPrimary,
      ),
    ),
    leading: IconButton(
      tooltip: '返回',
      onPressed: () => Navigator.maybePop(context),
      icon: TodayIcon(TodaySymbol.chevronLeft, size: 22, color: c.textPrimary),
    ),
  );
}

Widget _group(BuildContext context, List<Widget> rows) {
  final c = TodayColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: TodayGlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                indent: 17,
                endIndent: 17,
                height: 1,
                thickness: 1,
                color: c.divider,
              ),
            rows[i],
          ],
        ],
      ),
    ),
  );
}

Widget _row(
  BuildContext context,
  String title, {
  VoidCallback? onTap,
  Widget? trailing,
}) {
  final c = TodayColors.of(context);
  final icon = switch (title) {
    '置顶聊天' => inkArt('mini-pin', 26),
    '消息免打扰' => inkArt('mini-mute', 26),
    '开启声音' => inkArt('mini-speaker', 25),
    '查找聊天记录' => inkArt('mini-bubble', 26),
    '编辑搭子' => inkArt('mini-invite', 26),
    '陪伴记录' => inkArt('mini-calendar', 25),
    '聊天外观' => inkArt('palette', 31),
    _ => null,
  };
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(19, 10, 17, 10),
          child: Row(
            children: [
              if (icon != null) ...[
                SizedBox.square(
                    dimension: 32,
                    child: IconTheme(
                        data: IconThemeData(color: c.textPrimary, size: 26),
                        child: Center(child: icon))),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              trailing ??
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
  );
}

Widget _toggle(
  BuildContext context,
  String title,
  bool value,
  ValueChanged<bool>? onChanged,
  Color accent,
) =>
    _row(
      context,
      title,
      onTap: onChanged == null ? null : () => onChanged(!value),
      trailing: Transform.scale(
        scale: 1.05,
        alignment: Alignment.centerRight,
        child: Semantics(
          label: title,
          child: CupertinoSwitch(
            key: ValueKey(title),
            value: value,
            activeTrackColor: accent,
            inactiveTrackColor:
                TodayColors.of(context).isDark ? null : const Color(0xFFC7D7EA),
            onChanged: onChanged,
          ),
        ),
      ),
    );

class ChatSearchPage extends StatefulWidget {
  const ChatSearchPage({required this.info, super.key});
  final ChatInfoPage info;
  @override
  State<ChatSearchPage> createState() => ChatSearchPageState();
}

class ChatSearchPageState extends State<ChatSearchPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  void _reset() {
    _input.clear();
    _search('');
    _focus.requestFocus();
  }

  Timer? _debounce;
  int _sequence = 0;
  bool _loading = false, _failed = false;
  String _query = '';
  List<ChatMessage> _results = [];

  void _search(String value) {
    _debounce?.cancel();
    final sequence = ++_sequence;
    final query = value.trim();
    setState(() {
      _query = query;
      _failed = false;
      _loading = query.isNotEmpty;
      _results = [];
    });
    if (query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final gateway = widget.info.gateway;
        final id = widget.info.controller.conversationId;
        final results = gateway != null && id != null
            ? await gateway.searchChatMessages(id, query)
            : widget.info.controller.messages
                .where((message) => message.content.contains(query))
                .toList();
        if (mounted && sequence == _sequence) {
          setState(() => _results = results);
        }
      } catch (_) {
        if (mounted && sequence == _sequence) setState(() => _failed = true);
      } finally {
        if (mounted && sequence == _sequence) setState(() => _loading = false);
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _debounce?.cancel();
    _sequence++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: _appBar(context, '查找聊天记录'),
      bottomNavigationBar:
          _results.isEmpty || MediaQuery.viewInsetsOf(context).bottom > 0
              ? null
              : ApricotFooter(
                  bottom: 24,
                  child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed: _reset, child: const Text('重新搜索')))),
      body: Column(
        children: [
          ChatSearchHeader(
              input: _input,
              focus: _focus,
              onSearch: _search,
              reset: _reset,
              count: _results.length),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _failed
                    ? Center(
                        child: TextButton(
                          onPressed: () => _search(_query),
                          child: const Text('搜索失败，点击重试'),
                        ),
                      )
                    : _results.isEmpty
                        ? Center(
                            child: Text(
                              _query.isEmpty ? '输入关键词，查找这段对话' : '没有找到相关聊天记录',
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textSecondary,
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 28),
                            children: [
                              TodayGlassCard(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Column(
                                  children: [
                                    for (var index = 0;
                                        index < _results.length;
                                        index++)
                                      Builder(
                                        builder: (context) {
                                          final message = _results[index];
                                          return ChatRecordRow(
                                            avatar: message.role ==
                                                    ChatRole.user
                                                ? ClipOval(
                                                    child: UserAvatar(
                                                        useAppFallback: true,
                                                        username: '我',
                                                        avatarData: widget.info
                                                            .userAvatarData,
                                                        size: 62))
                                                : TodayCircleAvatar(
                                                    role:
                                                        widget.info.partnerRole,
                                                    size: 62),
                                            title: message.role == ChatRole.user
                                                ? '我'
                                                : widget.info.partnerName,
                                            preview: message.content,
                                            query: _query,
                                            time: message.createdAt,
                                            divider:
                                                index < _results.length - 1,
                                            onTap: () => Navigator.of(context)
                                                .push<void>(
                                              MaterialPageRoute(
                                                builder: (_) => ApricotScaffold(
                                                  appBar: _appBar(
                                                    context,
                                                    '聊天记录',
                                                  ),
                                                  body: SingleChildScrollView(
                                                    padding:
                                                        const EdgeInsets.all(
                                                      20,
                                                    ),
                                                    child: Column(
                                                      children: [
                                                        if (message.createdAt !=
                                                            null)
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                              bottom: 18,
                                                            ),
                                                            child: Text(
                                                              _date(
                                                                message
                                                                    .createdAt!,
                                                              ),
                                                              style: TextStyle(
                                                                color: c
                                                                    .textSecondary,
                                                              ),
                                                            ),
                                                          ),
                                                        MessageBubble(
                                                          message: message,
                                                          assistantRole: widget
                                                              .info.partnerRole,
                                                          imageUrlBuilder: widget
                                                              .info
                                                              .imageUrlBuilder,
                                                          imageAccessToken: widget
                                                              .info
                                                              .imageAccessToken,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
          ),
        ],
      ),
    );
  }
}

String _date(DateTime date) {
  final local = date.toUtc().add(const Duration(hours: 8));
  return '${local.month}/${local.day} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
