import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/core/widgets/center_toast.dart';

class AppearancePage extends StatefulWidget {
  const AppearancePage(
      {required this.store,
      this.roleId,
      this.partnerName,
      this.initialTab = 0,
      super.key});
  final AppearanceStore store;
  final String? roleId, partnerName;
  final int initialTab;
  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  late ChatAppearance _draft;
  bool _saving = false, _picking = false;
  int _tab = 0;
  @override
  void initState() {
    super.initState();
    _draft = widget.store.effective(widget.roleId);
    _tab = widget.initialTab == 1 ? 1 : 2;
  }

  Future<void> _save({bool reset = false}) async {
    setState(() => _saving = true);
    try {
      await widget.store.save(reset ? null : _draft, roleId: widget.roleId);
      if (!mounted) return;
      Navigator.of(context).pop();
      showCenterToast(context, reset ? '已恢复默认设置' : '聊天外观已保存');
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showCenterToast(context, '保存失败，请重试');
      }
    }
  }

  Future<void> _pickPhoto() async {
    setState(() => _picking = true);
    try {
      final result = await const MethodChannel('starry/device_tools')
          .invokeMapMethod<String, dynamic>('pickImage');
      if (!mounted || result == null) return;
      final bytes = result['bytes'] as Uint8List?;
      if (bytes == null) return;
      final path = await widget.store.importPhoto(bytes);
      if (mounted) {
        setState(() => _draft = _draft.copyWith(
            background: 'photo', photo: path, fade: 0, x: 0, y: 0, zoom: 1));
      }
    } catch (_) {
      if (mounted) showCenterToast(context, '无法读取图片，请重试');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final skins = _tab == 1 ? ChatSkin.originals : ChatSkin.all;
    final current = _tab == 1 ? _draft.background : _draft.bubble;
    final selectedName = _tab == 1 && _draft.background == 'photo'
        ? '相册背景'
        : skins.where((skin) => skin.id == current).firstOrNull?.name;
    return PopScope(
        canPop: !_saving && !_picking,
        child: ApricotScaffold(
            appBar: AppBar(
                title: Text(widget.roleId == null ? '外观设置' : '聊天外观'),
                centerTitle: true,
                actions: [
                  TextButton(
                      onPressed:
                          _saving || _picking ? null : () => _save(reset: true),
                      child: Text(widget.roleId == null ? '恢复默认' : '跟随全局',
                          style: TextStyle(color: c.accent, fontSize: 14)))
                ]),
            body: AppearanceScope(
                value: _draft,
                child: Column(children: [
                  Expanded(
                      child: IgnorePointer(
                          ignoring: _saving || _picking,
                          child: CustomScrollView(
                              key: ValueKey('appearance-catalog-$_tab'),
                              slivers: [
                                if (widget.roleId == null)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 10, 14, 12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          TodayGlassCard(
                                            radius: 22,
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 14, 16, 16),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '主题模式',
                                                  style: TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w800,
                                                    color: c.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 14),
                                                ValueListenableBuilder<
                                                    ThemeMode>(
                                                  valueListenable:
                                                      StarryThemeController
                                                          .instance,
                                                  builder: (context, mode, _) =>
                                                      TodayThemeModeChooser(
                                                    mode: mode,
                                                    onChanged: (next) {
                                                      StarryThemeController
                                                          .instance
                                                          .value = next;
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                SliverToBoxAdapter(
                                  child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          20, 4, 20, 12),
                                      child: TodaySegmentedTabs(
                                          labels: const ['背景', '气泡'],
                                          selected: _tab == 1 ? 0 : 1,
                                          onSelected: (i) {
                                            if (!_saving && !_picking) {
                                              setState(
                                                  () => _tab = i == 0 ? 1 : 2);
                                            }
                                          })),
                                ),
                                SliverToBoxAdapter(
                                  child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          20, 0, 20, 14),
                                      child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(23),
                                          child: SizedBox(
                                              height: 132,
                                              child: ChatWallpaper(
                                                  value: _draft,
                                                  child: Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              14),
                                                      child: LayoutBuilder(
                                                          builder: (_,
                                                                  bounds) =>
                                                              FittedBox(
                                                                  fit: BoxFit
                                                                      .scaleDown,
                                                                  alignment:
                                                                      Alignment
                                                                          .topCenter,
                                                                  child: SizedBox(
                                                                      width: bounds.maxWidth,
                                                                      child: Column(children: [
                                                                        Row(
                                                                            crossAxisAlignment:
                                                                                CrossAxisAlignment.start,
                                                                            children: [
                                                                              const AssistantAvatar(role: '女朋友', size: 36, cornerRadius: 18),
                                                                              const SizedBox(width: 8),
                                                                              Flexible(child: BubbleSurface(isUser: false, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: const Text('今天的心情怎么样？', style: TextStyle(fontSize: 15))))
                                                                            ]),
                                                                        const SizedBox(
                                                                            height:
                                                                                12),
                                                                        Align(
                                                                            alignment: Alignment
                                                                                .centerRight,
                                                                            child: BubbleSurface(
                                                                                isUser: true,
                                                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                                                                child: const Text('这个颜色好温柔。', style: TextStyle(fontSize: 15))))
                                                                      ]))))))))),
                                ),
                                if (_tab == 1)
                                  SliverPadding(
                                      padding: const EdgeInsets.fromLTRB(
                                          18, 0, 18, 18),
                                      sliver: SliverList.list(children: [
                                        const SizedBox(height: 14),
                                        OutlinedButton.icon(
                                            onPressed:
                                                _picking ? null : _pickPhoto,
                                            icon: const Icon(Icons
                                                .add_photo_alternate_outlined),
                                            label: const Text('从相册选择背景')),
                                        if (_draft.photo != null)
                                          TextButton(
                                              onPressed: () => setState(() =>
                                                  _draft = _draft.copyWith(
                                                      background: 'photo',
                                                      fade: 0)),
                                              child: const Text('使用我的照片')),
                                        if (_draft.background == 'photo') ...[
                                          _slider(
                                              '背景淡化',
                                              _draft.fade,
                                              0,
                                              .85,
                                              (v) => _draft =
                                                  _draft.copyWith(fade: v)),
                                          _slider(
                                              '照片缩放',
                                              _draft.zoom,
                                              1,
                                              2.5,
                                              (v) => _draft =
                                                  _draft.copyWith(zoom: v)),
                                          _slider(
                                              '左右位置',
                                              _draft.x,
                                              -1,
                                              1,
                                              (v) => _draft =
                                                  _draft.copyWith(x: v)),
                                          _slider(
                                              '上下位置',
                                              _draft.y,
                                              -1,
                                              1,
                                              (v) => _draft =
                                                  _draft.copyWith(y: v))
                                        ]
                                      ])),
                                SliverPadding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 0, 18, 18),
                                  sliver: SliverGrid.builder(
                                    itemCount: skins.length,
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                            crossAxisSpacing: 12,
                                            mainAxisSpacing: 12,
                                            childAspectRatio:
                                                _tab == 1 ? 1.5 : 1.35),
                                    itemBuilder: (_, index) =>
                                        _tile(skins[index]),
                                  ),
                                )
                              ])))
                ])),
            bottomNavigationBar: ApricotFooter(
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: _saving || _picking ? null : () => _save(),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selectedName != null && !_saving)
                                Flexible(
                                    child: Text('$selectedName · ',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                              Flexible(
                                  flex: 2,
                                  child: Text(_saving
                                      ? '正在保存…'
                                      : widget.roleId == null
                                          ? '保存为默认外观'
                                          : '应用到当前聊天'))
                            ]))))));
  }

  Widget _slider(String label, double value, double min, double max,
          void Function(double) change) =>
      Row(children: [
        SizedBox(
            width: 66,
            child: Text(label, style: const TextStyle(fontSize: 14))),
        Expanded(
            child: Slider(
                value: value,
                min: min,
                max: max,
                semanticFormatterCallback: (v) => label == '照片缩放'
                    ? '${v.toStringAsFixed(1)}倍'
                    : '${(v * 100).round()}%',
                onChanged: (v) => setState(() => change(v)))),
        SizedBox(
            width: 42,
            child: Text(
                label == '照片缩放'
                    ? '${value.toStringAsFixed(1)}×'
                    : '${(value * 100).round()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    color: TodayColors.of(context).textSecondary)))
      ]);

  Widget _tile(ChatSkin skin) {
    final c = TodayColors.of(context);
    final selected =
        _tab == 1 ? _draft.background == skin.id : _draft.bubble == skin.id;
    return Semantics(
        key: ValueKey('appearance-skin-${skin.id}'),
        selected: selected,
        button: true,
        label: skin.name,
        child: InkWell(
            onTap: () => setState(() => _draft = _draft.copyWith(
                background: _tab == 1 ? skin.id : null,
                bubble: _tab == 2 ? skin.id : null)),
            borderRadius: BorderRadius.circular(20),
            child: Container(
                decoration: BoxDecoration(
                    color: c.wash,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: selected ? c.accent : Colors.transparent,
                        width: 1.5)),
                child: Stack(children: [
                  Column(children: [
                    Expanded(
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                            child: _tab == 1
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: ChatWallpaper(
                                        value:
                                            ChatAppearance(background: skin.id),
                                        child: const SizedBox.expand()))
                                : Center(
                                    child: SkinBubbleFrame(
                                        skin: skin,
                                        isUser: true,
                                        compact: true,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 25, vertical: 13),
                                        child: const SizedBox(
                                            width: 70, height: 9))))),
                    Padding(
                        padding: const EdgeInsets.only(bottom: 7, top: 2),
                        child: Text(skin.name,
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: selected ? c.accent : c.textPrimary)))
                  ]),
                  if (selected)
                    Positioned(
                        top: 4,
                        right: 4,
                        child: Icon(Icons.check_circle_rounded,
                            color: c.accent, size: 19))
                ]))));
  }
}
