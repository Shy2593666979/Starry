import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';

class PersonalityPage extends StatefulWidget {
  const PersonalityPage({
    required this.options,
    required this.save,
    this.selected,
    this.companionName,
    this.companionRole,
    super.key,
  });

  final List<String> options;
  final String? selected;
  final Future<UserProfile> Function(String) save;
  final String? companionName;
  final String? companionRole;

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
          context,
          error is ApiException ? error.message : '暂时无法更新性格，请稍后重试',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final name = widget.companionName ?? '甜甜';
    final role = widget.companionRole ?? '女朋友';
    return PopScope(
      canPop: !_busy,
      child: ApricotScaffold(
        appBar: AppBar(title: const Text('星语'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
          children: [
            TodayPageHero(
              subtitleSize: 18,
              fontSize: 32,
              top: 18,
              title: '说话风格',
              subtitle: '选择$name的说话风格，让对话更符合你的喜好。',
              bottom: 22,
            ),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  for (var i = 0; i < widget.options.length; i++)
                    Builder(
                      builder: (context) {
                        final option = widget.options[i];
                        final selected = option == _selected;
                        return ApricotRow(
                          leading: TodayCircleAvatar(role: role, size: 82),
                          title: option,
                          subtitle: _descriptions[option] ?? '选择你喜欢的回应方式',
                          trailing: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  selected ? c.primaryBg : Colors.transparent,
                              border: Border.all(
                                color: selected
                                    ? c.primaryBg
                                    : c.textSecondary.withValues(alpha: 0.45),
                                width: 1.6,
                              ),
                            ),
                            child: selected
                                ? const Center(
                                    child: TodayIcon(
                                      TodaySymbol.check,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                          ),
                          showChevron: false,
                          showDivider: i < widget.options.length - 1,
                          onTap: _busy
                              ? null
                              : () => setState(() => _selected = option),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: ApricotFooter(
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: _busy || _selected == null ? null : _save,
              child: Text(_busy ? '正在保存…' : '保存'),
            ),
          ),
        ),
      ),
    );
  }
}
