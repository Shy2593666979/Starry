import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/design/starry_page.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';

class MemoryPage extends StatefulWidget {
  const MemoryPage({required this.gateway, super.key});

  final MemoryGateway gateway;

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  late Future<List<MemoryItem>> _memories;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _memories = widget.gateway.listMemories();
    });
  }

  Future<void> _addMemory() async {
    final controller = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加记忆'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(hintText: '例如：我喜欢浅烘咖啡'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (content == null || content.isEmpty) return;
    if (!mounted) return;
    try {
      await widget.gateway.addMemory(content);
      if (mounted) _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('保存失败，请稍后重试')));
      }
    }
  }

  Future<void> _deleteMemory(MemoryItem memory) async {
    final excerpt = memory.content.characters.take(40).toString();
    final confirmed = await showStarryConfirmDialog(context,
        title: '删除这条记忆？',
        message: '“$excerpt${excerpt == memory.content ? '' : '…'}”\n删除后无法恢复。',
        confirmLabel: '删除记忆',
        destructive: true);
    if (!mounted || confirmed != true) return;
    try {
      await widget.gateway.deleteMemory(memory.id);
      if (mounted) _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('删除失败，请稍后重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('长期记忆'),
        centerTitle: true,
      ),
      body: FutureBuilder<List<MemoryItem>>(
        future: _memories,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return StarryEmptyState(
              icon: Icons.cloud_off_outlined,
              title: '无法读取记忆',
              message: '检查网络后，再试一次。',
              action: OutlinedButton(
                onPressed: _refresh,
                child: const Text('重新加载'),
              ),
            );
          }
          final allMemories = snapshot.data ?? const [];
          if (allMemories.isEmpty) {
            return const StarryEmptyState(
              icon: Icons.psychology_outlined,
              title: '暂无长期记忆',
              message: '你可以手动添加，或在对话中说“记住……”',
            );
          }
          final memories = _query.isEmpty
              ? allMemories
              : allMemories
                  .where(
                    (m) => m.content.toLowerCase().contains(_query),
                  )
                  .toList();
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
              children: [
                const TodayPageHero(
                  fontSize: 33,
                  top: 26,
                  subtitleSize: 18,
                  title: '保存重要的记忆',
                  subtitle: '关于你们的喜好、重要日子与点滴。',
                  bottom: 24,
                ),
                TodayGlassCard(
                  radius: 24,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Row(
                    children: [
                      sketchIcon('search', 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                          style:
                              TextStyle(fontSize: 16.5, color: c.textPrimary),
                          decoration: InputDecoration(
                            hintText: '搜索记忆',
                            hintStyle: TextStyle(
                              fontSize: 16.5,
                              color: c.textSecondary,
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
                const ApricotLabel('记住的偏好与小事'),
                for (final memory in memories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TodayGlassCard(
                      radius: 22,
                      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                              padding: const EdgeInsets.only(top: 3, right: 12),
                              child: inkArt('doc', 34)),
                          Expanded(
                            child: Text(
                              memory.content,
                              style: TextStyle(
                                fontSize: 17,
                                height: 1.65,
                                fontWeight: FontWeight.w500,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _deleteMemory(memory),
                            tooltip: '删除记忆',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: ApricotFooter(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: _addMemory,
            child: const Text('新建记忆'),
          ),
        ),
      ),
    );
  }
}
