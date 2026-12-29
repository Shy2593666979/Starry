import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/data/local_chat_store.dart';
import 'package:flutter/material.dart';
import 'package:starry/shared/widgets/chat_record_row.dart';
import 'package:starry/shared/widgets/today_avatars.dart';

typedef HistoryItem = ({
  String title,
  String preview,
  DateTime? time,
  Widget avatar,
  VoidCallback open
});

class HistoryPage extends StatefulWidget {
  const HistoryPage({
    required this.store,
    required this.remote,
    required this.userId,
    required this.onOpenConversation,
    this.onStart,
    super.key,
  }) : loadItems = null;
  const HistoryPage.fromChats(
      {required this.loadItems, required this.onStart, super.key})
      : store = null,
        remote = null,
        userId = '',
        onOpenConversation = null;
  final Future<List<HistoryItem>> Function()? loadItems;
  final VoidCallback? onStart;

  final LocalChatStore? store;
  final ConversationGateway? remote;
  final String userId;
  final ValueChanged<LocalConversation>? onOpenConversation;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _query = '';
  bool _searching = false;
  late Future<List<_ConversationEntry>> _conversations;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _cached.clear();
    _conversations = Future.microtask(_loadConversations);
    if (mounted) setState(() {});
  }

  Future<List<_ConversationEntry>> _loadConversations() async {
    if (widget.loadItems != null) {
      return [
        for (final item in await widget.loadItems!())
          _ConversationEntry(
              id: '',
              title: item.title,
              updatedAt: item.time ?? DateTime(1970),
              item: item)
      ];
    }
    final local = await widget.store!.listConversations(widget.userId);
    final merged = <String, _ConversationEntry>{
      for (final item in local)
        item.id: _ConversationEntry(
          id: item.id,
          title: item.title,
          updatedAt: item.updatedAt,
        ),
    };
    try {
      final remote = await widget.remote!.listConversations();
      for (final item in remote) {
        merged.putIfAbsent(
          item.id,
          () => _ConversationEntry(
            id: item.id,
            title: item.title,
            updatedAt: item.createdAt,
          ),
        );
      }
    } on Exception {
      // Local history remains available while the server is offline.
    }
    final result = merged.values.toList(growable: false);
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  Future<void> _openConversation(_ConversationEntry summary) async {
    try {
      var conversation =
          await widget.store!.loadConversation(widget.userId, summary.id);
      if (conversation == null) {
        final messages = await widget.remote!.listMessages(summary.id);
        conversation = LocalConversation(
          id: summary.id,
          title: summary.title,
          messages: messages,
        );
        await widget.store!.saveConversation(
          userId: widget.userId,
          conversationId: summary.id,
          title: summary.title,
          messages: messages,
          timelineItems: messages,
          updatedAt: summary.updatedAt,
        );
      }
      if (mounted) widget.onOpenConversation!(conversation);
    } on Exception {
      if (!mounted) return;
      showCenterToast(context, '无法打开这条会话记录');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ApricotScaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: const Text('星语',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
            tooltip: '搜索',
            icon:
                _searching ? const Icon(Icons.close) : sketchIcon('search', 27),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: widget.onStart == null
          ? null
          : ApricotFooter(
              bottom: 24,
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: widget.onStart, child: const Text('发起聊天')))),
      body: Column(children: [
        if (MediaQuery.viewInsetsOf(context).bottom == 0)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: TodayPageHero(
              subtitleSize: 18,
              fontSize: 35,
              top: 22,
              title: '聊天记录',
              subtitle: '与朋友的聊天都在这里。',
              bottom: 22,
            ),
          ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: TodayGlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Row(
                children: [
                  sketchIcon('search', 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      style: TextStyle(
                        fontSize: 16,
                        color: TodayColors.of(context).textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: '搜索聊天内容',
                        hintStyle: TextStyle(
                          fontSize: 16,
                          color: TodayColors.of(context).textSecondary,
                        ),
                        filled: false,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 11),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
            child: RefreshIndicator(
          onRefresh: () async {
            _refresh();
            await _conversations;
          },
          child: FutureBuilder<List<_ConversationEntry>>(
            future: _conversations,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _HistoryState(
                  icon: Icons.storage_outlined,
                  title: '无法读取聊天记录',
                  subtitle: '请稍后重试',
                  onRetry: _refresh,
                );
              }
              final conversations =
                  (snapshot.data ?? const <_ConversationEntry>[])
                      .where((item) =>
                          item.title.toLowerCase().contains(_query) ||
                          (item.item?.preview.toLowerCase().contains(_query) ??
                              false))
                      .toList();
              if (conversations.isEmpty && _query.isNotEmpty) {
                return const Center(child: Text('没有找到相关会话'));
              }
              if (conversations.isEmpty) {
                return const _HistoryState(
                  icon: Icons.forum_outlined,
                  title: '暂无会话',
                  subtitle: '开始对话后，记录会保存在手机中',
                );
              }
              return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
                  itemCount: conversations.length,
                  itemBuilder: (context, index) {
                    final entry = conversations[index];
                    final first = index == 0,
                        last = index == conversations.length - 1;
                    final c = TodayColors.of(context);
                    Widget row(HistoryItem item) => ChatRecordRow(
                        title: item.title,
                        avatar: item.avatar,
                        preview: item.preview,
                        time: item.time,
                        divider: !last,
                        onTap: item.open);
                    return Container(
                        padding: EdgeInsets.fromLTRB(
                            14, first ? 4 : 0, 12, last ? 4 : 0),
                        decoration: BoxDecoration(
                            color: c.cardPrimary,
                            borderRadius: BorderRadius.vertical(
                                top: Radius.circular(first ? 22 : 0),
                                bottom: Radius.circular(last ? 22 : 0))),
                        child: entry.item != null
                            ? row(entry.item!)
                            : FutureBuilder<LocalConversation?>(
                                future: _cached.putIfAbsent(
                                    entry.id,
                                    () => widget.store!.loadConversation(
                                        widget.userId, entry.id)),
                                builder: (context, snapshot) {
                                  final messages = snapshot.data?.messages;
                                  final role = messages?.reversed
                                      .map((m) => m.assistantRole)
                                      .whereType<String>()
                                      .firstOrNull;
                                  final last = messages?.lastOrNull;
                                  return row((
                                    title: entry.title,
                                    avatar: TodayCircleAvatar(
                                        role: role ?? entry.title, size: 62),
                                    preview: last?.content ?? '查看聊天记录',
                                    time: last?.createdAt ?? entry.updatedAt,
                                    open: () => _openConversation(entry)
                                  ));
                                }));
                  });
            },
          ),
        ))
      ]),
    );
  }

  final _cached = <String, Future<LocalConversation?>>{};
}

class _ConversationEntry {
  const _ConversationEntry({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.item,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final HistoryItem? item;
}

class _HistoryState extends StatelessWidget {
  const _HistoryState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 150),
        Center(
            child: inkArt(
                icon == Icons.forum_outlined ? 'mini-bubble' : 'mini-storage',
                64)),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(subtitle, textAlign: TextAlign.center),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          Center(
            child: FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ),
        ],
      ],
    );
  }
}
