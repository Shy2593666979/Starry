import 'package:starry/core/design/ink_style.dart';
import 'dart:async';
import 'dart:convert';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/data/introduction_audio_player.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CompanionSelectionPage extends StatefulWidget {
  const CompanionSelectionPage({
    required this.gateway,
    required this.onComplete,
    super.key,
  });

  final CompanionSelectionGateway gateway;
  final Future<void> Function(UserProfile) onComplete;

  @override
  State<CompanionSelectionPage> createState() => _CompanionSelectionPageState();
}

class _CompanionSelectionPageState extends State<CompanionSelectionPage>
    with WidgetsBindingObserver {
  final _pager = PageController(viewportFraction: 1.0);
  final _audio = IntroductionAudioPlayer();
  final _selected = <String>{};
  List<RoleOption> _roles = [];
  Map<String, Map<String, dynamic>> _introductions = {};
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _sound = true;
  bool _grid = true;

  void _toggleLayout() {
    setState(() => _grid = !_grid);
    _stopVoice();
    if (_grid) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pager.hasClients || _roles.isEmpty) return;
      _pager.jumpToPage(_roles.length + _index);
      _scheduleVoice();
    });
  }

  Widget _choices() {
    final c = TodayColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
    return GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount:
                MediaQuery.sizeOf(context).width < 320 || scale > 1.4 ? 1 : 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 97 + 48 * scale),
        itemCount: _roles.length,
        itemBuilder: (context, i) {
          final role = _roles[i];
          final selected = _selected.contains(role.id);
          return Semantics(
              selected: selected,
              button: true,
              child: TodayGlassCard(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  onTap: _saving
                      ? null
                      : () => setState(() {
                            _index = i;
                            if (!_selected.remove(role.id)) {
                              _selected.add(role.id);
                            }
                          }),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipOval(child: _portrait(role, 74)),
                        const Spacer(),
                        Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(role.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary)),
                                Text(
                                    role.description.isEmpty
                                        ? role.typeLabel
                                        : role.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 14, color: c.textSecondary)),
                              ])),
                          Icon(
                              selected
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              size: 24,
                              color: selected ? c.primaryBg : c.textSecondary)
                        ])
                      ])));
        });
  }

  bool _foreground = true;
  String? _audioError;
  int _index = 0;
  int _voiceGeneration = 0;
  Timer? _voiceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.gateway.companionCandidates();
      final data = jsonDecode(
        await rootBundle.loadString('assets/onboarding/roles.json'),
      ) as List;
      if (!mounted) return;
      setState(() {
        _roles = items;
        _introductions = {
          for (final item in data)
            item['code'] as String: Map<String, dynamic>.from(item as Map),
        };
        _loading = false;
        if (items.isEmpty) _error = '暂时没有可选搭子，请稍后重试';
      });
      if (items.isNotEmpty && !_grid) {
        _scheduleVoice();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pager.hasClients) {
            _pager.jumpToPage(_roles.length);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '搭子加载失败，请检查网络后重试';
        });
      }
    }
  }

  String _code(RoleOption role) =>
      (role.avatarAsset ?? '').split('/').last.split('.').first;

  Map<String, dynamic> _intro(RoleOption role) =>
      _introductions[_code(role)] ?? {};

  String _line(RoleOption role) =>
      _intro(role)['intro'] as String? ?? role.openingLine;

  void _stopVoice() {
    _voiceGeneration++;
    _voiceTimer?.cancel();
    unawaited(_audio.stop());
  }

  void _scheduleVoice() {
    _stopVoice();
    if (!_sound || !_foreground || _saving || _roles.isEmpty) return;
    final generation = _voiceGeneration;
    _voiceTimer = Timer(const Duration(milliseconds: 280), () async {
      try {
        final data = await rootBundle
            .load('assets/onboarding/${_code(_roles[_index])}.m4a');
        if (!mounted || generation != _voiceGeneration) return;
        await _audio.play(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        if (mounted && generation == _voiceGeneration) {
          setState(() => _audioError = null);
        }
      } catch (_) {
        if (mounted && generation == _voiceGeneration) {
          setState(() => _audioError = '语音暂未播放，点击重听');
        }
      }
    });
  }

  void _nudge(int delta) {
    if (!_pager.hasClients || _roles.isEmpty) return;
    final page = _pager.page ?? 0;
    _pager.animateToPage(
      page.round() + delta,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _stopVoice();
  }

  Future<void> _submit() async {
    if (_selected.isEmpty || _saving) return;
    _stopVoice();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final profile = await widget.gateway.selectCompanions(_selected.toList());
      if (mounted) await widget.onComplete(profile);
    } catch (_) {
      if (mounted) setState(() => _error = '未能保存，请重试；已选搭子会保留');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopVoice();
    _pager.dispose();
    super.dispose();
  }

  Widget _portrait(RoleOption role, double size) {
    final data = role.avatarData;
    if (data != null && data.isNotEmpty) {
      return TodayCompanionArt(roleName: role.name, width: size, height: size);
    }
    return Image.asset(
      squareAvatarAsset(role.avatarAsset ?? assistantAvatarAsset(role.name)),
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }

  Widget _card(RoleOption role, double cardHeight) {
    final c = TodayColors.of(context);
    final selected = _selected.contains(role.id);
    final portraitSize = (cardHeight * 0.56).clamp(160.0, 262.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: TodayGlassCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                  child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipOval(child: _portrait(role, portraitSize)))),
            ),
            const SizedBox(height: 6),
            Text(
              role.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 29,
                height: 1.35,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _line(role),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                height: 1.45,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                TodayPillButton(
                  label: '听听我的声音',
                  leading: TodayIcon(
                    TodaySymbol.play,
                    size: 14,
                    color: c.textPrimary,
                  ),
                  onPressed: _saving
                      ? null
                      : () {
                          setState(() => _sound = true);
                          _scheduleVoice();
                        },
                ),
                TodayPillButton(
                  label: selected ? '已添加，再点取消' : '添加为我的搭子',
                  primary: selected,
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                            if (selected) {
                              _selected.remove(role.id);
                            } else {
                              _selected.add(role.id);
                            }
                          }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final pickedRoles = _roles.where((r) => _selected.contains(r.id)).toList();

    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('选几位喜欢的搭子'),
        centerTitle: true,
        actions: [
          IconButton(
              tooltip: _grid ? '滑动试听' : '多选列表',
              onPressed: _toggleLayout,
              icon: inkArt(_grid ? 'mini-headphones' : 'groups', 28))
        ],
        automaticallyImplyLeading: Navigator.of(context).canPop(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final cardHeight = (constraints.maxHeight - 150).clamp(320.0, 480.0);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TodayPageHero(
                  title: '选几位喜欢的搭子',
                  subtitle: _grid ? '可以多选，找到更合拍的伙伴。' : '左右滑动，听听 TA 的自我介绍',
                  top: _grid ? 32 : 2,
                  bottom: _grid ? 32 : 12,
                  fontSize: _grid ? 32 : 27,
                  subtitleSize: _grid ? 18 : 16.5,
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _roles.isEmpty
                        ? Center(
                            child: TextButton(
                              onPressed: _load,
                              child: Text(_error ?? '重新加载'),
                            ),
                          )
                        : _grid
                            ? _choices()
                            : PageView.builder(
                                controller: _pager,
                                itemCount: _roles.length * 3,
                                physics: const BouncingScrollPhysics(
                                  parent: PageScrollPhysics(),
                                ),
                                onPageChanged: (index) {
                                  final real = index % _roles.length;
                                  setState(() {
                                    _index = real;
                                    _audioError = null;
                                  });
                                  _scheduleVoice();
                                  if (index < _roles.length ||
                                      index >= _roles.length * 2) {
                                    WidgetsBinding.instance
                                        .addPostFrameCallback(
                                      (_) {
                                        if (mounted && _pager.hasClients) {
                                          _pager
                                              .jumpToPage(_roles.length + real);
                                        }
                                      },
                                    );
                                  }
                                },
                                itemBuilder: (_, index) {
                                  final real = index % _roles.length;
                                  return _card(_roles[real], cardHeight);
                                },
                              ),
              ),
              if (!_grid && _roles.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: '上一位',
                      onPressed: () => _nudge(-1),
                      icon: TodayIcon(
                        TodaySymbol.chevronLeft,
                        size: 20,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (var i = 0; i < _roles.length; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              i == _index ? c.textPrimary : Colors.transparent,
                          border: Border.all(
                            color:
                                i == _index ? c.textPrimary : c.textSecondary,
                            width: 1.2,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: '下一位',
                      onPressed: () => _nudge(1),
                      icon: TodayIcon(
                        TodaySymbol.chevronRight,
                        size: 20,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
              if (_audioError != null)
                TextButton(
                  onPressed: _scheduleVoice,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: c.accent,
                  ),
                  child:
                      Text(_audioError!, style: const TextStyle(fontSize: 12)),
                ),
              if (_error != null && _roles.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.danger),
                  ),
                ),
              if (!_grid)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(
                    children: [
                      for (final role in pickedRoles.take(4))
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Semantics(
                            label: '移除${role.displayName}',
                            button: true,
                            child: GestureDetector(
                              onTap: _saving
                                  ? null
                                  : () =>
                                      setState(() => _selected.remove(role.id)),
                              child: TodayCircleAvatar(
                                role: role.name,
                                size: 42,
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        '已添加 ${_selected.length} 位',
                        style: TextStyle(
                          fontSize: 16,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: ApricotFooter(
        child: Padding(
            padding: EdgeInsets.only(
                bottom:
                    _grid && MediaQuery.sizeOf(context).height >= 740 ? 18 : 0),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _selected.isEmpty || _saving ? null : _submit,
                child: Text(
                  _saving
                      ? '正在保存…'
                      : _selected.isEmpty
                          ? '至少添加一位搭子'
                          : _grid
                              ? '下一步'
                              : '选好了，开始聊天',
                ),
              ),
            )),
      ),
    );
  }
}
