import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/features/auth/presentation/role_edit_summary.dart';
import 'package:bingo/features/voices/data/voice_gateway.dart';
import 'package:bingo/features/voices/models/voice_option.dart';
import 'package:bingo/features/voices/presentation/voice_cover.dart';
import 'package:bingo/features/voices/presentation/voice_editor_page.dart';
import 'package:bingo/features/voices/presentation/voice_library_page.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:bingo/features/auth/presentation/role_editor_choices.dart';

import 'package:bingo/core/theme/app_theme.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/auth/presentation/avatar_crop_page.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:bingo/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RoleEditorPage extends StatefulWidget {
  const RoleEditorPage(
      {required this.gateway, required this.roles, this.role, super.key});
  final RoleGateway gateway;
  final List<RoleOption> roles;
  final RoleOption? role;

  @override
  State<RoleEditorPage> createState() => _RoleEditorPageState();
}

class _RoleEditorPageState extends State<RoleEditorPage>
    with WidgetsBindingObserver {
  static const _device = MethodChannel('bingo/device_tools');
  final _form = GlobalKey<FormState>();
  final _editorScroll = ScrollController();
  late final TextEditingController _name;
  late final TextEditingController _background;
  late final TextEditingController _speakingStyle;
  late final TextEditingController _roleType;
  bool get _builtin => widget.role != null && !widget.role!.identityEditable;
  static const _personalities = [
    '温柔体贴',
    '理性严谨',
    '幽默风趣',
    '积极活泼',
    '沉稳克制',
    '尖酸刻薄'
  ];
  static const _styleMeta = <String, ({String subtitle, IconData icon})>{
    '温柔体贴': (subtitle: '愿意先听你说完', icon: Icons.favorite_border_rounded),
    '理性严谨': (subtitle: '把复杂的事说明白', icon: Icons.article_outlined),
    '幽默风趣': (subtitle: '让聊天多一点笑意', icon: Icons.chat_bubble_outline_rounded),
    '积极活泼': (subtitle: '分享新鲜事和好心情', icon: Icons.auto_awesome_outlined),
    '沉稳克制': (subtitle: '有条理，也有耐心', icon: Icons.schedule_rounded),
    '尖酸刻薄': (subtitle: '说话直接，偶尔犀利', icon: Icons.volume_up_outlined),
  };
  bool _showCustomStyle = false;
  RoleOption? _role;
  String? _avatarData;
  String? _voiceId;
  String? _error;
  bool _busy = false;
  int _step = 0;
  bool get _wizard => widget.role == null;
  static const _steps = [
    '认识你的新搭子',
    '找到喜欢的聊天语气',
    '让 TA 更有个性',
    '一起补全 TA 的故事',
    '为 TA 选择一个声音'
  ];
  void _changeStep(int step) {
    setState(() {
      _step = step;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editorScroll.hasClients) _editorScroll.jumpTo(0);
    });
  }

  void _advance() {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    if (_step == 2 && (_traits.length < 2 || _traits.length > 3)) {
      showCenterToast(context, '请选择 2～3 个性格标签');
      return;
    }
    if (_step < 4) {
      _changeStep(_step + 1);
    } else {
      _save();
    }
  }

  Widget _stepHeader() => Column(children: [
        LinearProgressIndicator(
            value: (_step + 1) / 5,
            minHeight: 6,
            borderRadius: BorderRadius.circular(8),
            backgroundColor: ApricotScaffold.progressTrack,
            color: ApricotScaffold.accent),
        const SizedBox(height: 22),
        Row(children: [
          ClipOval(
              child: _avatarData != null
                  ? Image.memory(base64Decode(_avatarData!),
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                      gaplessPlayback: true)
                  : Image.asset('assets/avatars_square/girlfriend.webp',
                      width: 54, height: 54, fit: BoxFit.cover)),
          const SizedBox(width: 12),
          Expanded(
              child: Text(_steps[_step], style: ApricotScaffold.h2Style)),
        ]),
        const SizedBox(height: 12)
      ]);
  bool _playing = false;
  int _templateGeneration = 0;
  String _progress = '';
  List<VoiceOption> _voices = [];
  int _previewGeneration = 0;
  VoiceGateway? get _voiceGateway =>
      widget.gateway is VoiceGateway ? widget.gateway as VoiceGateway : null;
  late List<String> _traits;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _role = widget.role;
    _traits = List.of(widget.role?.traits ?? ['善于倾听', '陪伴聊天']);
    _name = TextEditingController(text: widget.role?.displayName);
    _roleType =
        TextEditingController(text: widget.role?.relationship ?? '陪伴伙伴');
    _speakingStyle =
        TextEditingController(text: widget.role?.speakingStyle ?? '温柔体贴');
    _background = TextEditingController(text: widget.role?.background);
    _avatarData = widget.role?.avatarData;
    _voiceId = widget.role?.voiceId;
    _loadVoices();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _previewGeneration++;
      unawaited(_device.invokeMethod<void>('stopPreviewAudio'));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_device.invokeMethod<void>('stopPreviewAudio'));
    _previewGeneration++;
    _name.dispose();
    _background.dispose();
    _speakingStyle.dispose();
    _roleType.dispose();
    _editorScroll.dispose();
    super.dispose();
  }

  static const _standeeTemplates = <(String key, String label)>[
    ('girlfriend', '元气女孩'),
    ('boyfriend', '温柔男生'),
    ('bestie', '甜酷闺蜜'),
    ('bro', '阳光兄弟'),
    ('senior_sister', '温柔学姐'),
    ('senior_brother', '清冷学长'),
    ('teacher', '知性导师'),
    ('fitness', '运动搭子'),
    ('confidant', '治愈树洞'),
    ('child', '可爱萌娃'),
  ];
  String? _selectedTemplate;

  Future<void> _selectStandeeTemplate(String key) async {
    final generation = ++_templateGeneration;
    try {
      final data = await rootBundle.load('assets/avatars_square/$key.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(),
          targetWidth: 512, targetHeight: 512, allowUpscaling: false);
      final frame = await codec.getNextFrame();
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      if (!mounted || generation != _templateGeneration || png == null) return;
      setState(() {
        _selectedTemplate = key;
        _avatarData = base64Encode(png.buffer.asUint8List());
      });
    } catch (_) {
      if (mounted) showCenterToast(context, '立绘模板读取失败，请重试');
    }
  }

  Future<void> _chooseAvatar() async {
    _templateGeneration++;
    try {
      final picked =
          await _device.invokeMapMethod<String, dynamic>('pickImage');
      if (!mounted || picked == null) return;
      final image = await Navigator.of(context).push<Uint8List>(
          MaterialPageRoute(
              builder: (_) =>
                  AvatarCropPage(image: picked['bytes'] as Uint8List)));
      if (image != null && mounted) {
        _templateGeneration++;
        setState(() {
          _selectedTemplate = null;
          _avatarData = base64Encode(image);
        });
      }
    } on PlatformException catch (error) {
      if (mounted) showCenterToast(context, error.message ?? '无法打开相册，请重试');
    }
  }

  Future<RoleOption> _persist({required bool draft}) async {
    final result = await widget.gateway.saveRole(
      id: _role?.id,
      name: _name.text.trim(),
      prompt: _builtin
          ? (_background.text.trim().isEmpty
              ? '陪伴用户自然交流。'
              : _background.text.trim())
          : _background.text.trim(),
      background: _builtin ? null : _background.text.trim(),
      speakingStyle: _speakingStyle.text.trim(),
      relationship: _roleType.text.trim(),
      personalityTags: _traits,
      roleType: _roleType.text.trim(),
      personality: _personalities.contains(_speakingStyle.text.trim())
          ? _speakingStyle.text.trim()
          : null,
      avatarData: _avatarData,
      voiceId: _voiceId,
      draft: draft,
      traits: _traits,
    );
    _role = result;
    return result;
  }

  Future<void> _loadVoices() async {
    final gateway = _voiceGateway;
    if (gateway == null) return;
    try {
      final voices = await gateway.listVoices();
      if (mounted) {
        setState(() {
          _voices = voices;
          _voiceId ??= voices
              .where((voice) => voice.ready && voice.scope == 'system')
              .firstOrNull
              ?.id;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() =>
            _error = error is ApiException ? error.message : '音色库加载失败，请重试');
      }
    }
  }

  Future<void> _pickVoice() async {
    final gateway = _voiceGateway;
    if (gateway == null) return;
    _previewGeneration++;
    await _device.invokeMethod<void>('stopPreviewAudio');
    if (!mounted) return;
    final voice = await Navigator.of(context).push<VoiceOption>(
        MaterialPageRoute(
            builder: (_) => VoiceLibraryPage(
                gateway: gateway, picking: true, selectedId: _voiceId)));
    if (!mounted) return;
    if (voice != null) {
      setState(() {
        _voiceId = voice.id;
        _playing = false;
      });
    }
    await _loadVoices();
  }

  Future<void> _record() async {
    final gateway = _voiceGateway;
    if (gateway == null) return;
    _previewGeneration++;
    await _device.invokeMethod<void>('stopPreviewAudio');
    if (!mounted) return;
    final voice = await Navigator.of(context).push<VoiceOption>(
        MaterialPageRoute(builder: (_) => VoiceEditorPage(gateway: gateway)));
    if (!mounted) return;
    if (voice?.ready == true) setState(() => _voiceId = voice!.id);
    await _loadVoices();
  }

  Future<void> _preview() async {
    if (_playing) {
      await _device.invokeMethod<void>('stopPreviewAudio');
      return;
    }
    final voiceId = _voiceId;
    if (voiceId == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = '正在生成中文试听…';
    });
    try {
      final generation = ++_previewGeneration;
      final audio = await _voiceGateway!.previewVoice(voiceId);
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _busy = false;
        _playing = true;
        _progress = '';
      });
      await _device.invokeMethod<void>('playPreviewAudio', audio);
    } on Exception catch (error) {
      if (mounted) {
        setState(() =>
            _error = error is ApiException ? error.message : '试听失败，请稍后重试');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _playing = false;
          _progress = '';
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_traits.length < 2 || _traits.length > 3) {
      showCenterToast(context, '请选择 2～3 个性格标签');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _progress = '正在保存搭子…';
    });
    try {
      await _device.invokeMethod<void>('stopPreviewAudio');
      final role = await _persist(draft: false);
      if (mounted) Navigator.of(context).pop(role);
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _error = error is ApiException ? error.message : '保存失败，请检查网络后重试';
          if (_wizard && error is ApiException && error.fields.isNotEmpty) {
            const steps = {
              'avatar_data': 0,
              'name': 0,
              'character_name': 0,
              'relationship': 0,
              'role_type': 0,
              'speaking_style': 1,
              'personality': 1,
              'personality_tags': 2,
              'traits': 2,
              'background': 3,
              'prompt': 3,
              'voice_id': 4,
              'voice_source_id': 4,
              'description': 4
            };
            _step = steps[error.fields.first.split('.').last] ?? _step;
          }
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _editorScroll.hasClients) _editorScroll.jumpTo(0);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = '';
        });
      }
    }
  }

  Widget _traitPicker() => RoleTraitPicker(
      selected: _traits,
      onToggle: (label) {
        if (!_traits.contains(label) && _traits.length >= 3) {
          showCenterToast(context, '最多选择 3 个性格标签');
          return;
        }
        setState(() {
          _traits.contains(label) ? _traits.remove(label) : _traits.add(label);
        });
      });

  Widget _voicePicker(String voiceLabel) {
    final chosen = _voices.where((v) => v.id == _voiceId).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ApricotPanel(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(children: [
            ApricotRow(
                key: const ValueKey('voice-selector'),
                title: '当前音色：$voiceLabel',
                subtitle: chosen?.description.isNotEmpty == true
                    ? chosen!.description
                    : '从音色库中选择',
                leading: chosen == null
                    ? const ApricotCircleIcon(Icons.mic_none_rounded)
                    : ClipOval(child: VoiceCover(id: chosen.id, size: 42)),
                showDivider: false,
                onTap: _pickVoice),
            const SizedBox(height: 4),
            VoiceSummary(
                label: voiceLabel,
                playing: _playing,
                preview:
                    _voiceId == null || _voiceGateway == null ? null : _preview,
                select: null),
          ])),
      const SizedBox(height: 12),
      ApricotPanel(
          child: ApricotRow(
              title: '创建新音色',
              showDivider: false,
              onTap: _record)),
      if (_voices.isEmpty && _voiceGateway != null)
        Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: _loadVoices,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('重新加载音色'))),
    ]);
  }

  Widget _field(
          {required String keyName,
          required TextEditingController controller,
          required String hint,
          required int limit,
          int lines = 1,
          bool editable = true,
          bool requiredValue = true}) =>
      TextFormField(
          key: ValueKey(keyName),
          controller: controller,
          readOnly: !editable,
          minLines: lines,
          maxLines: lines + (lines > 1 ? 2 : 0),
          maxLength: limit,
          style: const TextStyle(
              fontSize: 15,
              height: 1.6,
              fontWeight: FontWeight.w400,
              color: ApricotScaffold.fieldText),
          decoration: InputDecoration(
              hintText: hint,
              counterText: '',
              filled: false,
              isDense: true,
              hintStyle: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: ApricotScaffold.searchHint),
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none),
          validator: requiredValue && editable
              ? (value) => (value?.trim().isEmpty ?? true) ? '请填写此项人物资料' : null
              : null);

  Widget _avatarPicker() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        Center(
            child: Semantics(
                button: !_builtin,
                label: '选择人物头像',
                child: InkWell(
                    onTap: _builtin ? null : _chooseAvatar,
                    borderRadius: BorderRadius.circular(56),
                    child: Column(children: [
                      Container(
                          width: 110,
                          height: 110,
                          decoration: const BoxDecoration(
                              color: ApricotScaffold.softApricot,
                              shape: BoxShape.circle),
                          clipBehavior: Clip.antiAlias,
                          child: _builtin
                              ? AssistantAvatar(
                                  role: widget.role!.name,
                                  size: 110,
                                  cornerRadius: 55)
                              : _avatarData != null
                                  ? UserAvatar(
                                      avatarData: _avatarData, size: 110)
                                  : const Icon(
                                      Icons.add_photo_alternate_outlined,
                                      size: 32,
                                      color: ApricotScaffold.accent)),
                      const SizedBox(height: 9),
                      if (!_builtin)
                        Text(_avatarData == null ? '上传头像' : '更换头像',
                            style: ApricotScaffold.smallStyle),
                    ])))),
        if (!_builtin) ...[
          const SizedBox(height: 14),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0;
                        index < _standeeTemplates.length;
                        index++) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Builder(builder: (_) {
                        final (key, label) = _standeeTemplates[index];
                        final selected = _selectedTemplate == key;
                        return Semantics(
                            key: ValueKey('avatar-template-$key'),
                            button: true,
                            selected: selected,
                            label: '选用$label透明立绘',
                            child: InkWell(
                                onTap: () => _selectStandeeTemplate(key),
                                borderRadius: BorderRadius.circular(14),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 160),
                                          width: 54,
                                          height: 54,
                                          decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color:
                                                  ApricotScaffold.softApricot,
                                              border: Border.all(
                                                  color: selected
                                                      ? ApricotScaffold.accent
                                                      : Colors.white,
                                                  width: 2)),
                                          clipBehavior: Clip.antiAlias,
                                          child: Image.asset(
                                              'assets/avatars_square/$key.webp',
                                              fit: BoxFit.cover,
                                              cacheWidth: 160)),
                                      const SizedBox(height: 4),
                                      Text(label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: selected
                                                  ? ApricotScaffold.accent
                                                  : ApricotScaffold.muted)),
                                    ])));
                      }),
                    ],
                  ])),
        ],
      ]);

  List<Widget> _identityFields() => [
        _avatarPicker(),
        const SizedBox(height: 14),
        ApricotFieldBox(
            label: '人物名称',
            child: _field(
                keyName: 'role-name',
                controller: _name,
                hint: '给 TA 起一个亲切的名字',
                limit: 30,
                editable: !_builtin)),
        const SizedBox(height: 12),
        ApricotFieldBox(
            label: '人物关系',
            child: _field(
                keyName: 'role-relationship',
                controller: _roleType,
                hint: '例如：朋友、学姐、一起运动的搭子',
                limit: 30,
                editable: !_builtin)),
        if (!_builtin) ...[
          const ApricotLabel('常用关系', top: 18, bottom: 10),
          Wrap(spacing: 9, runSpacing: 9, children: [
            for (final relation in ['陪伴伙伴', '朋友', '闺蜜', '好兄弟', '学姐', '同事'])
              ApricotChip(
                  label: relation,
                  selected: _roleType.text == relation,
                  onTap: () => setState(() => _roleType.text = relation))
          ])
        ],
      ];

  List<Widget> _styleFields() => [
        ApricotPanel(
            child: Column(children: [
          for (var i = 0; i < _personalities.length; i++)
            Builder(builder: (context) {
              final style = _personalities[i];
              final meta = _styleMeta[style]!;
              final selected = _speakingStyle.text == style;
              return ApricotRow(
                  title: style,
                  subtitle: meta.subtitle,
                  leading: ApricotCircleIcon(meta.icon),
                  trailing: ApricotRadioIndicator(
                      selected: selected, checkmark: true),
                  showChevron: false,
                  showDivider: i < _personalities.length - 1,
                  onTap: () => setState(() {
                        _speakingStyle.text = style;
                        _showCustomStyle = false;
                      }));
            })
        ])),
        if (_showCustomStyle || !_personalities.contains(_speakingStyle.text))
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ApricotFieldBox(
                  label: '自定义表达方式',
                  child: _field(
                      keyName: 'role-speaking-style',
                      controller: _speakingStyle,
                      hint: '例如：口语自然、简洁幽默，先倾听再给建议',
                      limit: 1000,
                      lines: 2)))
        else
          Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextButton(
                      onPressed: () => setState(() => _showCustomStyle = true),
                      child: const Text('自定义表达方式',
                          style: TextStyle(
                              fontSize: 13, color: ApricotScaffold.muted))))),
        if (_builtin)
          const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('说话风格仅对你生效，共享搭子的其他人物资料保持一致。',
                  style: ApricotScaffold.smallStyle)),
      ];

  List<Widget> _traitFields() => [
        if (_builtin) const ApricotLabel('性格标签', top: 8, bottom: 10),
        if (_builtin)
          Wrap(spacing: 9, runSpacing: 9, children: [
            for (final label in _traits) ApricotChip(label: label, selected: true)
          ])
        else
          _traitPicker()
      ];

  List<Widget> _backgroundFields() => [
        ApricotFieldBox(
            label: '人物背景',
            child: _field(
                keyName: 'role-background',
                controller: _background,
                hint: '喜欢听你说生活里的小事，周末会去逛花市，也愿意陪你慢慢把烦恼理清楚。',
                limit: 2000,
                lines: 6,
                editable: !_builtin)),
        const SizedBox(height: 10),
        const Text('可以写下你们怎么认识、TA 的习惯和喜欢的话题。',
            style: ApricotScaffold.paragraphStyle),
      ];

  List<Widget> _voiceFields(String voiceLabel) => [
        _voicePicker(voiceLabel),
      ];

  Future<void> _editField(String title, TextEditingController field, int limit,
      {List<String> options = const []}) async {
    final result = await showRoleSheet<String>(context, title,
        RoleFieldSheet(initial: field.text, limit: limit, options: options));
    if (mounted && result != null) setState(() => field.text = result);
  }

  Future<void> _editTags() async {
    final result = await showRoleSheet<List<String>>(
        context, '性格标签', RoleTagsSheet(_traits));
    if (mounted && result != null) setState(() => _traits = result);
  }

  Future<void> _editAvatar() async {
    final key = await showRoleSheet<String>(
        context,
        '人物头像',
        Builder(
            builder: (context) => Column(children: [
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final (key, label) in _standeeTemplates)
                      InkWell(
                          onTap: () => Navigator.pop(context, key),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Image.asset('assets/avatars_square/$key.webp',
                                width: 68, height: 68),
                            Text(label, style: const TextStyle(fontSize: 12))
                          ]))
                  ]),
                  const SizedBox(height: 16),
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, 'upload'),
                      child: const Text('从相册选择'))
                ])));
    if (!mounted || key == null) return;
    if (key == 'upload') {
      await _chooseAvatar();
    } else {
      await _selectStandeeTemplate(key);
    }
  }

  List<Widget> _summary(String voiceLabel) => [
        ApricotPanel(
            featured: true,
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Semantics(
                  label: '人物头像',
                  button: !_builtin,
                  child: InkWell(
                      onTap: _builtin ? null : _editAvatar,
                      borderRadius: BorderRadius.circular(46),
                      child: ClipOval(
                          child: _avatarData == null || _builtin
                              ? AssistantAvatar(
                                  role: widget.role!.name,
                                  size: 91,
                                  cornerRadius: 46)
                              : UserAvatar(
                                  avatarData: _avatarData, size: 91)))),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(_builtin ? '官方搭子' : _name.text,
                        style: ApricotScaffold.h1Style),
                    const SizedBox(height: 4),
                    Text(_builtin ? _roleType.text : '轻触头像更换照片',
                        style: ApricotScaffold.smallStyle)
                  ]))
            ])),
        const SizedBox(height: 12),
        ApricotPanel(
            child: Column(children: [
          RoleSummaryRow('人物名称', Text(_name.text),
              onTap: _builtin ? null : () => _editField('人物名称', _name, 30)),
          RoleSummaryRow('人物关系', Text(_roleType.text),
              onTap: _builtin
                  ? null
                  : () => _editField('人物关系', _roleType, 30,
                      options: const ['陪伴伙伴', '朋友', '闺蜜', '好兄弟', '学姐', '同事'])),
          RoleSummaryRow(
              '说话风格',
              Text(_speakingStyle.text,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              showDivider: false,
              onTap: () => _editField('说话风格', _speakingStyle, 1000,
                  options: _personalities)),
        ])),
        ApricotSplitHeader('性格标签',
            action: _builtin ? null : '编辑',
            onAction: _builtin ? null : _editTags),
        Wrap(spacing: 9, runSpacing: 9, children: [
          for (final tag in _traits)
            ApricotChip(
                label: tag,
                selected: true,
                onTap: _builtin ? null : _editTags)
        ]),
        const SizedBox(height: 12),
        RoleSummaryRow(
            '人物背景',
            Text(_background.text.isEmpty ? '未填写' : _background.text,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            showDivider: false,
            onTap: _builtin
                ? () =>
                    showRoleSheet<void>(context, '人物背景', Text(_background.text))
                : () => _editField('人物背景', _background, 2000)),
        const SizedBox(height: 12),
        VoiceSummary(
            label: voiceLabel,
            playing: _playing,
            preview:
                _voiceId == null || _voiceGateway == null ? null : _preview,
            select: _voiceGateway == null ? null : _pickVoice),
        if (_builtin)
          const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('共享搭子的身份资料不可修改，偏好仅对你生效。',
                  style: ApricotScaffold.smallStyle)),
      ];

  @override
  Widget build(BuildContext context) {
    final voiceLabel =
        _voices.where((v) => v.id == _voiceId).firstOrNull?.name ??
            widget.role?.voiceName ??
            '尚未选择';
    final sections = <List<Widget> Function()>[
      _identityFields,
      _styleFields,
      _traitFields,
      _backgroundFields,
      () => _voiceFields(voiceLabel)
    ];
    return PopScope(
        canPop: !_busy && (!_wizard || _step == 0),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_busy && _wizard && _step > 0) _changeStep(_step - 1);
        },
        child: ApricotScaffold(
          appBar: AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              centerTitle: true,
              actions: [
                if (_wizard)
                  Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Center(
                          child: Text('${_step + 1} / 5',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: ApricotScaffold.accent))))
              ],
              leading: _wizard && _step > 0
                  ? IconButton(
                      tooltip: '上一步',
                      onPressed: _busy ? null : () => _changeStep(_step - 1),
                      icon: const Icon(Icons.chevron_left_rounded))
                  : null,
              title: Text(widget.role == null ? '创建搭子' : '编辑搭子',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w500))),
          body: SafeArea(
              top: false,
              child: AbsorbPointer(
                  absorbing: _busy,
                  child: Form(
                      key: _form,
                      child: ListView(
                          controller: _editorScroll,
                          padding: _wizard
                              ? const EdgeInsets.fromLTRB(16, 16, 16, 24)
                              : const EdgeInsets.fromLTRB(16, 20, 16, 24),
                          children: [
                            if (_wizard) ...[
                              _stepHeader(),
                              const SizedBox(height: 10)
                            ],
                            if (_error != null)
                              Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFFCE9E3),
                                      borderRadius: BorderRadius.circular(16)),
                                  child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.info_outline_rounded,
                                            size: 19,
                                            color: BingoPalette.primaryText),
                                        const SizedBox(width: 9),
                                        Expanded(
                                            child: Text(_error!,
                                                style: const TextStyle(
                                                    fontSize: 13,
                                                    height: 1.5,
                                                    color: BingoPalette
                                                        .primaryText)))
                                      ])),
                            if (_wizard)
                              ...sections[_step]()
                            else
                              ..._summary(voiceLabel),
                            if (_busy)
                              Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Text(_progress,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          color: BingoPalette.muted))),
                          ])))),
          bottomNavigationBar: ApricotFooter(
              child: Row(children: [
            Expanded(
                child: FilledButton(
                    onPressed: _busy
                        ? null
                        : _wizard
                            ? _advance
                            : _save,
                    style: FilledButton.styleFrom(
                        backgroundColor: BingoPalette.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 51),
                        shape: const StadiumBorder()),
                    child: Text(
                        _busy
                            ? '请稍候…'
                            : _wizard
                                ? (_step < 4 ? '下一步' : '创建搭子')
                                : '保存修改',
                        style: ApricotScaffold.buttonTextStyle))),
          ])),
        ));
  }
}
