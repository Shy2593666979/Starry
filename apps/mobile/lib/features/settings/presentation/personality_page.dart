import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/center_toast.dart';
import 'package:bingo/features/auth/models/auth_models.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';

class PersonalityPage extends StatefulWidget {
  const PersonalityPage(
      {required this.options, required this.save, this.selected, super.key});
  final List<String> options;
  final String? selected;
  final Future<UserProfile> Function(String) save;

  @override
  State<PersonalityPage> createState() => _PersonalityPageState();
}

class _PersonalityPageState extends State<PersonalityPage> {
  static const _descriptions = {
    '温柔体贴': '愿意先听你说完',
    '理性严谨': '把复杂的事说明白',
    '幽默风趣': '让聊天多一点笑意',
    '积极活泼': '分享新鲜事和好心情',
    '沉稳克制': '有条理，也有耐心',
    '尖酸刻薄': '说话直接，偶尔犀利',
  };
  static const _icons = {
    '温柔体贴': Icons.favorite_border_rounded,
    '理性严谨': Icons.article_outlined,
    '幽默风趣': Icons.chat_bubble_outline_rounded,
    '积极活泼': Icons.auto_awesome_outlined,
    '沉稳克制': Icons.schedule_rounded,
    '尖酸刻薄': Icons.volume_up_outlined,
  };
  String? _selected;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.options.contains(widget.selected)
        ? widget.selected
        : widget.options.firstOrNull;
  }

  Future<void> _save() async {
    if (_busy || _selected == null) return;
    setState(() => _busy = true);
    try {
      final profile = await widget.save(_selected!);
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.pop(context, profile);
    } on Exception catch (error) {
      if (mounted) {
        showCenterToast(
            context, error is ApiException ? error.message : '暂时无法更新性格，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_busy,
      child: ApricotScaffold(
        appBar: AppBar(title: const Text('性格与偏好'), centerTitle: true),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              const ApricotPanel(
                  featured: true,
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 21),
                  child: Column(children: [
                    Text('说话风格',
                        textAlign: TextAlign.center,
                        style: ApricotScaffold.h1Style),
                    SizedBox(height: 4),
                    Text('选择你更喜欢的表达方式',
                        textAlign: TextAlign.center,
                        style: ApricotScaffold.smallStyle),
                  ])),
              const SizedBox(height: 12),
              ApricotPanel(
                  child: Column(children: [
                for (var i = 0; i < widget.options.length; i++)
                  Builder(builder: (context) {
                    final option = widget.options[i];
                    final selected = option == _selected;
                    return ApricotRow(
                        title: option,
                        subtitle: _descriptions[option] ?? '选择你喜欢的回应方式',
                        leading: ApricotCircleIcon(
                            _icons[option] ?? Icons.auto_awesome_outlined),
                        trailing: ApricotRadioIndicator(
                            selected: selected, checkmark: true),
                        showChevron: false,
                        showDivider: i < widget.options.length - 1,
                        onTap: _busy
                            ? null
                            : () => setState(() => _selected = option));
                  }),
              ])),
            ]),
        bottomNavigationBar: ApricotFooter(
            child: FilledButton(
                onPressed: _busy || _selected == null ? null : _save,
                child: Text(_busy ? '正在保存…' : '保存'))),
      ));
}
