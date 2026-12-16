import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';

class CompanionLibraryPage extends StatefulWidget {
  const CompanionLibraryPage(
      {required this.gateway,
      required this.onRole,
      required this.onCreate,
      super.key});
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

  List<RoleOption> get _visible => (_roles ?? [])
      .where((role) =>
          (_tab == 0 || role.identityEditable) &&
          '${role.displayName} ${role.typeLabel} ${role.description}'
              .toLowerCase()
              .contains(_query.toLowerCase()))
      .toList();

  Future<void> _open(RoleOption role) async {
    await widget.onRole(role.id);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return ApricotScaffold(
        appBar: AppBar(title: const Text('我的搭子'), centerTitle: true),
        bottomNavigationBar: ApricotFooter(
            child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: () async {
                      await widget.onCreate();
                      if (mounted) await _load();
                    },
                    child: const Text('创建搭子')))),
        body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  SizedBox(
                      height: 43,
                      child: TextField(
                          onChanged: (value) =>
                              setState(() => _query = value.trim()),
                          style: const TextStyle(
                              fontSize: 14, color: ApricotScaffold.ink),
                          decoration: InputDecoration(
                              hintText: '查找搭子',
                              hintStyle: const TextStyle(
                                  fontSize: 14,
                                  color: ApricotScaffold.searchHint),
                              prefixIcon: const Icon(Icons.search_rounded,
                                  size: 20, color: ApricotScaffold.searchHint),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  borderSide: BorderSide.none),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  borderSide: const BorderSide(
                                      color: ApricotScaffold.chipSelectedBorder))))),
                  const SizedBox(height: 12),
                  ApricotTabs(
                      padding: EdgeInsets.zero,
                      tabs: const [
                        (value: 0, label: '全部搭子'),
                        (value: 1, label: '我创建的'),
                      ],
                      selected: _tab,
                      onSelected: (index) => setState(() => _tab = index)),
                  const SizedBox(height: 14),
                  if (_error != null)
                    TextButton(onPressed: _load, child: Text(_error!)),
                  if (_roles == null && _error == null)
                    const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator())),
                  if (_roles != null && visible.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                            child: Text('还没有符合条件的搭子。',
                                style: ApricotScaffold.smallStyle))),
                  if (visible.isNotEmpty) ...[
                    _featuredHero(visible.first),
                    if (visible.length > 1) ...[
                      const SizedBox(height: 12),
                      ApricotPanel(
                          child: Column(children: [
                        for (var i = 1; i < visible.length; i++)
                          _roleRow(visible[i],
                              showDivider: i < visible.length - 1),
                      ])),
                    ],
                  ],
                ])));
  }

  Widget _featuredHero(RoleOption role) => ApricotPanel(
      key: ValueKey('library-role-${role.id}'),
      featured: true,
      padding: const EdgeInsets.symmetric(vertical: 21, horizontal: 14),
      onTap: () => _open(role),
      child: Column(children: [
        AssistantAvatar(role: role.name, size: 91, cornerRadius: 46),
        const SizedBox(height: 10),
        Text(role.displayName, style: ApricotScaffold.h1Style),
        const SizedBox(height: 4),
        Text(
            role.description.isEmpty ? role.typeLabel : role.description,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: ApricotScaffold.smallStyle),
      ]));

  Widget _roleRow(RoleOption role, {required bool showDivider}) => ApricotRow(
      key: ValueKey('library-role-${role.id}'),
      title: role.displayName,
      subtitle: role.description.isEmpty ? role.typeLabel : role.description,
      leading: AssistantAvatar(role: role.name, size: 50, cornerRadius: 25),
      showDivider: showDivider,
      onTap: () => _open(role));
}
