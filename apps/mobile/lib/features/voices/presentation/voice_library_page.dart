import 'dart:async';

import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/bingo_confirm_dialog.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/chat/data/reply_audio_player.dart';
import 'package:bingo/features/voices/data/voice_gateway.dart';
import 'package:bingo/features/voices/models/voice_option.dart';
import 'package:bingo/features/voices/presentation/voice_cover.dart';
import 'package:bingo/features/voices/presentation/voice_editor_page.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class VoiceLibraryPage extends StatefulWidget {
  const VoiceLibraryPage(
      {required this.gateway,
      this.roles,
      this.picking = false,
      this.selectedId,
      this.onChanged,
      super.key});
  final VoiceGateway gateway;
  final RoleGateway? roles;
  final bool picking;
  final String? selectedId;
  final Future<void> Function()? onChanged;
  @override
  State<VoiceLibraryPage> createState() => _VoiceLibraryPageState();
}

class _VoiceLibraryPageState extends State<VoiceLibraryPage>
    with WidgetsBindingObserver {
  static const _device = MethodChannel('bingo/device_tools');
  final _streamAudio = ReplyAudioPlayer(channelSuffix: 'PreviewStreamAudio');
  List<VoiceOption>? _voices;
  String? _selected, _playing, _error, _gender;
  int _tab = 0, _generation = 0;
  bool _applying = false;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selected = widget.selectedId;
    _load(initial: true);
  }

  Future<void> _stop() async {
    final gateway = widget.gateway;
    if (gateway is StreamingVoiceGateway) {
      (gateway as StreamingVoiceGateway).stopVoicePreview();
    }
    await Future.wait([
      _streamAudio.stop(),
      _device.invokeMethod<void>('stopPreviewAudio').catchError((_) {}),
    ]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _generation++;
      if (_playing != null) setState(() => _playing = null);
      unawaited(_stop());
    }
  }

  @override
  void dispose() {
    _generation++;
    _refresh?.cancel();
    unawaited(_stop());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load({bool initial = false}) async {
    try {
      final voices = await widget.gateway.listVoices();
      if (!mounted) return;
      setState(() {
        _voices = voices;
        _error = null;
        final chosen =
            voices.where((voice) => voice.id == _selected).firstOrNull;
        if (initial && chosen != null) _tab = _scopeIndex(chosen.scope);
        if (chosen == null) _selected = null;
      });
      _refresh?.cancel();
      if (voices.any((voice) => voice.status == 'processing')) {
        _refresh = Timer(const Duration(seconds: 4), _load);
      }
    } catch (error) {
      if (mounted) {
        setState(() =>
            _error = error is ApiException ? error.message : '音色库加载失败，请重试');
      }
    }
  }

  int _scopeIndex(String scope) => scope == 'system'
      ? 1
      : scope == 'community'
          ? 2
          : 0;

  List<VoiceOption> get _visible => (_voices ?? [])
      .where((voice) =>
          _scopeIndex(voice.scope) == _tab &&
          (_gender == null || voice.gender == _gender))
      .toList();

  VoiceOption? get _chosen =>
      (_voices ?? []).where((voice) => voice.id == _selected).firstOrNull;

  Future<void> _preview(VoiceOption voice) async {
    final generation = ++_generation;
    final stop = _playing == voice.id;
    setState(() {
      _playing = stop ? null : voice.id;
      _error = null;
    });
    try {
      await _stop();
      if (stop || !mounted || generation != _generation) return;
      final gateway = widget.gateway;
      if (gateway is StreamingVoiceGateway) {
        try {
          await for (final chunk in (gateway as StreamingVoiceGateway)
              .streamVoicePreview(voice.id)) {
            if (!mounted || generation != _generation) return;
            await _streamAudio.add(chunk);
          }
          if (mounted && generation == _generation) await _streamAudio.finish();
          return;
        } on ApiException catch (error) {
          if (error.statusCode != 404) rethrow;
        }
      }
      if (!mounted || generation != _generation) return;
      final audio = await widget.gateway.previewVoice(voice.id);
      if (!mounted || generation != _generation) return;
      await _device.invokeMethod<void>('playPreviewAudio', audio);
    } catch (error) {
      if (mounted && generation == _generation) {
        unawaited(_streamAudio.stop());
        setState(
            () => _error = error is ApiException ? error.message : '试听失败，请重试');
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _playing = null);
    }
  }

  Future<void> _edit([VoiceOption? voice]) async {
    _generation++;
    if (_playing != null) setState(() => _playing = null);
    await _stop();
    if (!mounted) return;
    final result = await Navigator.of(context).push<VoiceOption>(
        MaterialPageRoute(
            builder: (_) =>
                VoiceEditorPage(gateway: widget.gateway, voice: voice)));
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _selected = result.id;
        _tab = 0;
        _gender = null;
      });
    }
    await _load();
  }

  Future<void> _delete(VoiceOption voice) async {
    final confirmed = await showBingoConfirmDialog(context,
        title: '删除这个音色？',
        message: '音色删除后无法恢复，正在使用的音色需要先为搭子更换。',
        confirmLabel: '删除音色',
        destructive: true,
        icon: Icons.graphic_eq_rounded);
    if (confirmed != true || !mounted) return;
    try {
      _generation++;
      if (_playing != null) setState(() => _playing = null);
      await _stop();
      await widget.gateway.deleteVoice(voice.id);
      await _load();
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error is ApiException ? error.message : '删除失败，请重试');
      }
    }
  }

  Future<void> _apply() async {
    final voice = _chosen;
    if (voice == null || !voice.ready || _applying) return;
    _generation++;
    await _stop();
    if (!mounted) return;
    if (widget.picking) {
      Navigator.pop(context, voice);
      return;
    }
    final roles = widget.roles;
    if (roles == null) return;
    setState(() => _applying = true);
    try {
      final choices = await roles.listRoles();
      if (!mounted) return;
      if (choices.isEmpty) {
        showCenterToast(context, '先创建或添加一位搭子吧');
        return;
      }
      final roleId = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          backgroundColor: ApricotScaffold.canvas,
          isScrollControlled: true,
          builder: (sheet) => SafeArea(
              child: SizedBox(
                  height: MediaQuery.sizeOf(sheet).height * .6,
                  child: Column(children: [
                    const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('给哪位搭子使用？', style: ApricotScaffold.h2Style)),
                    Expanded(
                        child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                          ApricotPanel(
                              child: Column(children: [
                            for (var i = 0; i < choices.length; i++)
                              ApricotRow(
                                  title: choices[i].displayName,
                                  subtitle: choices[i].voiceName ?? '尚未选择音色',
                                  leading: AssistantAvatar(
                                      role: choices[i].name,
                                      size: 42,
                                      cornerRadius: 21),
                                  trailing: choices[i].voiceId == voice.id
                                      ? const Icon(Icons.check_rounded,
                                          size: 18,
                                          color: ApricotScaffold.accent)
                                      : null,
                                  showChevron: false,
                                  showDivider: i < choices.length - 1,
                                  onTap: () =>
                                      Navigator.pop(sheet, choices[i].id)),
                          ])),
                        ])),
                  ]))));
      if (roleId == null || !mounted) return;
      await widget.gateway.assignRoleVoice(roleId, voice.id);
      await widget.onChanged?.call();
      if (mounted) showCenterToast(context, '音色已应用');
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error is ApiException ? error.message : '设置失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Widget _playBadge(VoiceOption voice) => Semantics(
      label: '试听${voice.name}',
      button: true,
      child: GestureDetector(
          onTap: voice.hasAudio ? () => _preview(voice) : null,
          child: ClipOval(
              child: VoiceCover(
                  id: voice.id,
                  size: 36,
                  showPlay: voice.hasAudio,
                  playing: _playing == voice.id))));

  Widget _featuredHero(VoiceOption voice) {
    final selected = _selected == voice.id;
    return ApricotPanel(
        key: ValueKey('voice-asset-${voice.id}'),
        featured: true,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        onTap: voice.ready
            ? () => setState(() => _selected = voice.id)
            : voice.editable
                ? () => _edit(voice)
                : null,
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
                child: Text(voice.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ApricotScaffold.h2Style)),
            if (selected) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check_rounded,
                  size: 18, color: ApricotScaffold.accent),
            ],
            if (voice.editable)
              PopupMenuButton<String>(
                  tooltip: '管理${voice.name}',
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  onSelected: (action) =>
                      action == 'edit' ? _edit(voice) : _delete(voice),
                  itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('编辑音色')),
                        PopupMenuItem(value: 'delete', child: Text('删除音色'))
                      ]),
          ]),
          const SizedBox(height: 12),
          Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: ApricotScaffold.playerBg,
                  borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                _playBadge(voice),
                const SizedBox(width: 12),
                Expanded(
                    child: voice.hasAudio
                        ? GestureDetector(
                            onTap: () => _preview(voice),
                            child: const ApricotWaveform(barCount: 28))
                        : Text(voice.statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ApricotScaffold.smallStyle)),
                const SizedBox(width: 10),
                Text(voice.hasAudio ? '0:12' : '',
                    style: ApricotScaffold.smallStyle),
              ])),
        ]));
  }

  Widget _voiceRow(VoiceOption voice, {required bool showDivider}) {
    final selected = _selected == voice.id;
    return InkWell(
        key: ValueKey('voice-asset-${voice.id}'),
        onTap: voice.ready
            ? () => setState(() => _selected = voice.id)
            : voice.editable
                ? () => _edit(voice)
                : null,
        child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: showDivider
                ? const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: ApricotScaffold.line)))
                : null,
            child: Row(children: [
              _playBadge(voice),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    Text(voice.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ApricotScaffold.rowTitleStyle),
                    const SizedBox(height: 6),
                    if (voice.hasAudio)
                      GestureDetector(
                          onTap: () => _preview(voice),
                          child: const ApricotWaveform(
                              barCount: 22, height: 22))
                    else
                      Text(voice.statusLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ApricotScaffold.smallStyle),
                  ])),
              const SizedBox(width: 8),
              ApricotRadioIndicator(selected: selected, checkmark: true),
              if (voice.editable)
                PopupMenuButton<String>(
                    tooltip: '管理${voice.name}',
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    onSelected: (action) =>
                        action == 'edit' ? _edit(voice) : _delete(voice),
                    itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('编辑音色')),
                          PopupMenuItem(value: 'delete', child: Text('删除音色'))
                        ]),
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return ApricotScaffold(
      appBar: AppBar(
          title: Text(widget.picking ? '选择音色' : '我的音色'),
          centerTitle: true,
          actions: [
            TextButton(
                key: const ValueKey('create-voice'),
                onPressed: _edit,
                child: const Text('录制'))
          ]),
      body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                ApricotTabs(
                    padding: EdgeInsets.zero,
                    tabs: const [
                      (value: 0, label: '我的音色'),
                      (value: 1, label: '系统音色'),
                      (value: 2, label: '社区音色'),
                    ],
                    selected: _tab,
                    onSelected: (tab) => setState(() {
                          _tab = tab;
                          _gender = null;
                        })),
                if (_tab != 0) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 9, runSpacing: 9, children: [
                    for (final item in [
                      (null, '全部'),
                      ('male', '男声'),
                      ('female', '女声')
                    ])
                      ApricotChip(
                          label: item.$2,
                          selected: _gender == item.$1,
                          onTap: () => setState(() => _gender = item.$1)),
                  ]),
                ],
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        Text(_error!,
                            style:
                                const TextStyle(color: ApricotScaffold.danger)),
                        TextButton(onPressed: _load, child: const Text('重新加载'))
                      ])),
                if (_voices == null && _error == null)
                  const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: CircularProgressIndicator())),
                if (_voices != null && visible.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                          child: Text(
                              _tab == 0 ? '创建一个属于自己的声音吧。' : '暂无符合条件的音色。',
                              style: ApricotScaffold.smallStyle))),
                if (visible.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _featuredHero(visible.first),
                  if (visible.length > 1) ...[
                    const SizedBox(height: 12),
                    ApricotPanel(
                        child: Column(children: [
                      for (var i = 1; i < visible.length; i++)
                        _voiceRow(visible[i],
                            showDivider: i < visible.length - 1),
                    ])),
                  ],
                ],
                if (_tab == 0) ...[
                  const SizedBox(height: 12),
                  ApricotPanel(
                      child: ApricotRow(
                          title: '创建新音色',
                          leading: const ApricotCircleIcon(Icons.add_rounded,
                              size: 36, iconSize: 18),
                          showDivider: false,
                          onTap: _edit)),
                ],
              ])),
      bottomNavigationBar: ApricotFooter(
          child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed:
                      _chosen?.ready == true && !_applying ? _apply : null,
                  child: Text(_applying
                      ? '正在设置…'
                      : widget.picking
                          ? '使用此音色'
                          : '给搭子使用')))),
    );
  }
}
