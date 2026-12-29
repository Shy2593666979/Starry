import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';

class CompanionLibraryPage extends StatefulWidget {
  const CompanionLibraryPage({
    required this.gateway,
    required this.onRole,
    required this.onCreate,
    super.key,
  });

  final RoleGateway gateway;
  final Future<void> Function(String) onRole;
  final Future<void> Function() onCreate;

  @override
  State<CompanionLibraryPage> createState() => _CompanionLibraryPageState();
}

class _CompanionLibraryPageState extends State<CompanionLibraryPage> {
  List<RoleOption>? _roles;
  String? _error;
  String _query = '';
  int _tab = 0;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final roles = await widget.gateway.listRoles();
      if (mounted) {
        setState(() {
          _roles = roles;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = '搭子列表加载失败，请重试');
    }
  }

  List<RoleOption> get _visible => (_roles ?? []).where((role) {
        final matchTab = switch (_tab) {
          1 => role.identityEditable,
          2 => role.sourcePublicationId != null,
          _ => true,
        };
        if (!matchTab) return false;
        if (_query.isEmpty) return true;
        return '${role.displayName} ${role.typeLabel} ${role.description}'
            .toLowerCase()
            .contains(_query.toLowerCase());
      }).toList();

  Future<void> _open(RoleOption role) async {
    await widget.onRole(role.id);
    if (mounted) await _load();
  }

  Future<void> _create() async {
    await widget.onCreate();
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final visible = _visible;
    return ApricotScaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: const Text('我的搭子',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: _searching ? '关闭搜索' : '搜索搭子',
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _query = '';
                _tab = 0;
              }
            }),
            icon: sketchIcon('search', 24),
          ),
        ],
      ),
      bottomNavigationBar: ApricotFooter(
        bottom: 21,
        child: SizedBox(
          width: double.infinity,
          height: 49,
          child: FilledButton(
            onPressed: _create,
            child: const Text('添加新搭子'),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
          children: [
            const TodayPageHero(
              subtitleSize: 19,
              fontSize: 35,
              top: 8,
              title: '我的星语搭子',
              subtitle: '与熟悉的搭子继续聊天。',
              bottom: 31,
            ),
            if (_searching) ...[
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
                        onChanged: (value) =>
                            setState(() => _query = value.trim()),
                        style: TextStyle(fontSize: 16.5, color: c.textPrimary),
                        decoration: InputDecoration(
                          hintText: '搜索搭子',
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
              const SizedBox(height: 12),
              TodaySegmentedTabs(
                labels: const ['全部', '我创建的', '社区添加'],
                selected: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
              const SizedBox(height: 14),
            ],
            if (_error != null)
              TextButton(onPressed: _load, child: Text(_error!)),
            if (_roles == null && _error == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_roles != null && visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: Text(
                    '还没有符合条件的搭子。',
                    style: TextStyle(fontSize: 15, color: c.textSecondary),
                  ),
                ),
              ),
            if (visible.isNotEmpty)
              TodayGlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      ApricotRow(
                        key: ValueKey('library-role-${visible[i].id}'),
                        title: visible[i].displayName,
                        minHeight: 105,
                        titleStyle: TextStyle(
                            fontSize: 21,
                            height: 1.26,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary),
                        subtitleStyle: TextStyle(
                            fontSize: 16.5,
                            height: 1.35,
                            fontWeight: FontWeight.w400,
                            color: c.textSecondary),
                        subtitleLines: 1,
                        subtitle: visible[i].lastMessage ??
                            (visible[i].description.isEmpty
                                ? visible[i].typeLabel
                                : visible[i].description),
                        leading: AssistantAvatar(
                          role: visible[i].name,
                          size: 76,
                          cornerRadius: 38,
                          backgroundColor: c.avatarBg,
                        ),
                        showDivider: i < visible.length - 1,
                        onTap: () => _open(visible[i]),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
