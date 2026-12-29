import 'package:starry/core/design/ink_style.dart';
import 'dart:async';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/presentation/role_edit_summary.dart';
import 'package:starry/features/auth/presentation/voice_record_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/voices/data/voice_gateway.dart';
import 'package:starry/features/voices/models/voice_option.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class VoiceEditorPage extends StatefulWidget {
  const VoiceEditorPage({required this.gateway, this.voice, super.key});
  final VoiceGateway gateway;
  final VoiceOption? voice;
  @override
  State<VoiceEditorPage> createState() => _VoiceEditorPageState();
}

class _VoiceEditorPageState extends State<VoiceEditorPage>
    with WidgetsBindingObserver {
  static const _device = MethodChannel('starry/device_tools');
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _description;
  late String _gender;
  VoiceOption? _asset;
  bool _busy = false, _playing = false;
  String? _error, _stage;
  int _generation = 0;
  bool _consent = false;
  late bool _showForm = widget.voice != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _asset = widget.voice;
    _name = TextEditingController(text: widget.voice?.name);
    _description = TextEditingController(text: widget.voice?.description);
    _gender = widget.voice?.gender ?? 'unknown';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _generation++;
      unawaited(_stop());
    }
  }

  Future<void> _stop() =>
      _device.invokeMethod<void>('stopPreviewAudio').catchError((_) {});

  @override
  void dispose() {
    _generation++;
    unawaited(_stop());
    WidgetsBinding.instance.removeObserver(this);
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<VoiceOption> _saveMetadata() async {
    final value = _asset == null
        ? await widget.gateway.createVoice(
            name: _name.text.trim(),
            description: _description.text.trim(),
            gender: _gender)
        : await widget.gateway.updateVoice(_asset!.id,
            name: _name.text.trim(),
            description: _description.text.trim(),
            gender: _gender);
    _asset = value;
    return value;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final asset = await _saveMetadata();
      if (mounted) Navigator.pop(context, asset);
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error is ApiException ? error.message : '保存失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record() async {
    if (!_form.currentState!.validate() || _busy) return;
    _generation++;
    await _stop();
    if (!mounted) return;
    final bytes = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(builder: (_) => const VoiceRecordPage()));
    if (!mounted || bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _stage = '正在上传录音…';
    });
    try {
      final asset = await _saveMetadata();
      final job = await widget.gateway.cloneVoice(asset.id, bytes);
      final deadline = DateTime.now().add(const Duration(minutes: 5));
      while (mounted && DateTime.now().isBefore(deadline)) {
        final status = await widget.gateway.voiceJob(job);
        if (!mounted) return;
        setState(() => _stage = switch (status['stage']) {
              'uploading' => '正在准备录音…',
              'verifying' => '正在验证新音色…',
              'pending' => '录音已收到，等待处理…',
              _ => '正在复刻声音…',
            });
        if (status['status'] == 'ready') {
          final assets = await widget.gateway.listVoices();
          if (mounted) {
            setState(() {
              _asset =
                  assets.where((item) => item.id == asset.id).firstOrNull ??
                      asset;
              _stage = '音色已保存，可以试听或给搭子使用。';
            });
          }
          return;
        }
        if (status['status'] == 'failed' || status['status'] == 'cancelled') {
          throw ApiException(status['error'] as String? ?? '复刻未完成，请重新录制');
        }
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      if (mounted) setState(() => _stage = '任务仍在后台处理，可返回音色库查看。');
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error is ApiException ? error.message : '复刻失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview() async {
    final asset = _asset;
    if (asset == null || !asset.hasAudio) return;
    final generation = ++_generation;
    final stop = _playing;
    setState(() {
      _playing = !stop;
      _error = null;
    });
    try {
      await _stop();
      if (stop) return;
      final audio = await widget.gateway.previewVoice(asset.id);
      if (!mounted || generation != _generation) return;
      await _device.invokeMethod<void>('playPreviewAudio', audio);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error = '试听失败，请重试');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('星语'),
        centerTitle: true,
      ),
      body: !_showForm
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                  const TodayPageHero(
                      title: '创建新音色',
                      subtitle: '通过录制你的声音，生成专属音色。',
                      fontSize: 33,
                      subtitleSize: 18,
                      top: 32,
                      bottom: 28),
                  TodayGlassCard(
                      radius: 22,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('录音须知',
                                style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary)),
                            for (final tip in const [
                              ('mini-microphone', '在安静的环境中录制，尽量减少背景噪音。'),
                              ('doc', '录制 15～60 秒，请自然朗读屏幕上的文字。'),
                              ('mini-headphones', '保持音量平稳，录完后可以试听和重录。')
                            ])
                              ApricotRow(
                                  leading: CircleAvatar(
                                      radius: 25,
                                      backgroundColor: c.soft,
                                      child: inkArt(tip.$1, 30)),
                                  title: tip.$2,
                                  showChevron: false,
                                  showDivider: tip.$1 != 'mini-headphones',
                                  minHeight: 86)
                          ])),
                  const SizedBox(height: 16),
                  TodayGlassCard(
                      radius: 20,
                      child: CheckboxListTile(
                          value: _consent,
                          onChanged: (v) =>
                              setState(() => _consent = v ?? false),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text('这是我的声音，或我已获得声音本人的授权',
                              style: TextStyle(
                                  fontSize: 16, color: c.textPrimary)))),
                  Center(
                      child: TextButton(
                          onPressed: () => setState(() => _showForm = true),
                          child: const Text('只创建音色资料')))
                ])
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                children: [
                  TodayPageHero(
                    title: widget.voice == null ? '创建新音色' : '编辑音色',
                    subtitle: '通过录制你的声音，生成专属音色。独立保存，多个搭子都能使用。',
                    bottom: 14,
                  ),
                  const ApricotLabel('音色名称'),
                  TodayGlassField(
                    leading: TodayIcon(
                      TodaySymbol.voice,
                      size: 19,
                      color: c.textSecondary,
                    ),
                    child: TextFormField(
                      key: const ValueKey('voice-name'),
                      controller: _name,
                      maxLength: 60,
                      style: TextStyle(fontSize: 17, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: '给这个声音起个名字',
                        hintStyle:
                            TextStyle(fontSize: 16, color: c.textSecondary),
                        counterText: '',
                        filled: false,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      validator: (value) =>
                          value?.trim().isNotEmpty == true ? null : '请填写音色名称',
                    ),
                  ),
                  const ApricotLabel('声音类型'),
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    children: [
                      for (final entry in [
                        ('unknown', '不限'),
                        ('female', '女声'),
                        ('male', '男声'),
                      ])
                        ApricotChip(
                          label: entry.$2,
                          selected: _gender == entry.$1,
                          onTap: _busy
                              ? null
                              : () => setState(() => _gender = entry.$1),
                        ),
                    ],
                  ),
                  const ApricotLabel('音色描述'),
                  TodayGlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    child: TextFormField(
                      controller: _description,
                      minLines: 3,
                      maxLines: 4,
                      maxLength: 200,
                      style: TextStyle(fontSize: 17, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: '例如：温柔、自然、语速舒缓',
                        hintStyle:
                            TextStyle(fontSize: 16, color: c.textSecondary),
                        counterText: '',
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  const ApricotLabel('我的声音'),
                  if (_asset?.hasAudio == true) ...[
                    VoiceSummary(
                      label: _name.text.trim().isEmpty
                          ? '当前录音'
                          : _name.text.trim(),
                      playing: _playing,
                      preview: _busy ? null : _preview,
                      select: null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TodayGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 17),
                    child: ApricotRow(
                      title: _asset?.hasAudio == true ? '重新录制声音' : '录制我的声音',
                      subtitle: '准备 15～60 秒的声音',
                      leading: TodayIcon(
                        TodaySymbol.voice,
                        size: 19,
                        color: c.textSecondary,
                      ),
                      showDivider: false,
                      onTap: _busy ? null : _record,
                    ),
                  ),
                  if (_busy)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: LinearProgressIndicator(
                        color: c.progressFill,
                        backgroundColor: c.soft,
                      ),
                    ),
                  if (_stage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _stage!,
                        style: TextStyle(fontSize: 15, color: c.accent),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(color: c.danger, fontSize: 14),
                      ),
                    ),
                ],
              ),
            ),
      bottomNavigationBar: ApricotFooter(
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: !_showForm
                ? !_consent
                    ? null
                    : () {
                        _name.text = '我的音色';
                        setState(() => _showForm = true);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _record();
                        });
                      }
                : _busy
                    ? null
                    : _save,
            child: Text(_showForm ? '保存音色' : '开始录制'),
          ),
        ),
      ),
    );
  }
}
