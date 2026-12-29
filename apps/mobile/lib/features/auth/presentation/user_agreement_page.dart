import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:starry/features/auth/presentation/legal_document_data.dart';

class UserAgreementPage extends StatefulWidget {
  const UserAgreementPage({this.privacy = false, super.key});
  final bool privacy;

  @override
  State<UserAgreementPage> createState() => _UserAgreementPageState();
}

class _UserAgreementPageState extends State<UserAgreementPage> {
  static const _device = MethodChannel('starry/device_tools');
  static const _repository = 'https://github.com/Shy2593666979/Starry';
  late final _sections =
      (widget.privacy ? privacyPolicySections : userAgreementSections)
          .map((section) => (
                section.title,
                section.paragraphs.first,
                section.paragraphs.skip(1).join('\n\n')
              ))
          .toList();
  late final _sectionKeys = List.generate(_sections.length, (_) => GlobalKey());

  Future<void> _openRepository() async {
    try {
      await _device.invokeMethod<void>('openProjectRepository');
    } on Exception {
      await Clipboard.setData(const ClipboardData(text: _repository));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('无法打开浏览器，仓库链接已复制')));
    }
  }

  Widget _paragraph(String text) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Text(text,
          style: TextStyle(
              fontSize: 16,
              height: 1.7,
              color: TodayColors.of(context).textSecondary)));

  Widget _privacySection(int index) {
    final c = TodayColors.of(context);
    final paragraphs = privacyPolicySections[index].paragraphs;
    if (index == 2) {
      final providers = <(String, List<String>)>[];
      for (final paragraph in paragraphs.skip(2)) {
        if (paragraph.contains(' · ')) {
          providers.add((paragraph, <String>[]));
        } else {
          providers.last.$2.add(paragraph);
        }
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final paragraph in paragraphs.take(2)) _paragraph(paragraph),
        for (final provider in providers)
          Container(
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
                color: c.wash,
                border: Border.all(color: c.cardBorder),
                borderRadius: BorderRadius.circular(14)),
            child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                initiallyExpanded: provider.$1.startsWith('Yukisbox'),
                title: Text(provider.$1,
                    style:
                        TextStyle(fontSize: 15, height: 1.6, color: c.accent)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  for (final paragraph in provider.$2) _paragraph(paragraph)
                ]),
          ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final paragraph in paragraphs) _paragraph(paragraph),
    ]);
  }

  @override
  Widget build(BuildContext context) => ApricotScaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        actions: [
          PopupMenuButton<int>(
            tooltip: '目录',
            icon: inkArt('doc', 31),
            itemBuilder: (_) => [
              for (var i = 0; i < _sections.length; i++)
                PopupMenuItem(
                    value: i,
                    child: Text(
                        '${(i + 1).toString().padLeft(2, '0')}  ${_sections[i].$1}'))
            ],
            onSelected: (index) => Scrollable.ensureVisible(
                _sectionKeys[index].currentContext!,
                duration: const Duration(milliseconds: 280)),
          )
        ],
        title: Text(widget.privacy ? '隐私政策' : '用户协议',
            style: const TextStyle(fontSize: 18)),
      ),
      body: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
          child: TodayPageHero(
            title: widget.privacy ? '星语隐私政策' : '《星语用户协议》',
            fontSize: 32,
            top: 22,
            subtitle: widget.privacy ? '把隐私，说清楚' : '遇见之前的小约定',
            bottom: 12,
          ),
        ),
        Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TodayGlassCard(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 6),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var index = 0;
                                index < _sections.length;
                                index++)
                              Padding(
                                  key: _sectionKeys[index],
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  child: DecoratedBox(
                                      decoration: BoxDecoration(
                                          border: index == 0
                                              ? null
                                              : Border(
                                                  top: BorderSide(
                                                      color: TodayColors.of(
                                                              context)
                                                          .divider))),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                                padding: EdgeInsets.only(
                                                    top: index == 0 ? 0 : 14),
                                                child: Text(
                                                    '${index + 1}　${_sections[index].$1}',
                                                    style: ApricotScaffold
                                                        .h2Style
                                                        .copyWith(
                                                            color: TodayColors
                                                                    .of(context)
                                                                .textPrimary))),
                                            if (widget.privacy)
                                              _privacySection(index)
                                            else ...[
                                              _paragraph(_sections[index].$2),
                                              _paragraph(_sections[index].$3),
                                            ],
                                            if (!widget.privacy && index == 5)
                                              TextButton(
                                                  onPressed: () => Navigator.of(
                                                          context)
                                                      .push<void>(MaterialPageRoute(
                                                          builder: (_) =>
                                                              const PrivacyPolicyPage())),
                                                  child: const Text('查看隐私政策'))
                                          ]))),
                          ])),
                  const SizedBox(height: 14),
                  TodayGlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                      color: TodayColors.of(context).soft,
                                      borderRadius: BorderRadius.circular(12)),
                                  child: Icon(Icons.code_rounded,
                                      color:
                                          TodayColors.of(context).textPrimary,
                                      size: 22)),
                              const SizedBox(width: 11),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text('项目创作者',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: TodayColors.of(context)
                                                .textSecondary)),
                                    const SizedBox(height: 4),
                                    Text('田明广',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: TodayColors.of(context)
                                                .textPrimary)),
                                    const SizedBox(height: 2),
                                    Text('Mingguang.Tian',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: TodayColors.of(context)
                                                .textSecondary))
                                  ]))
                            ]),
                            _paragraph(
                                '把陪伴变成一个名字、一种性格、一个熟悉的声音。感谢每一个愿意体验和提出建议的人。'),
                            const SizedBox(height: 12),
                            Divider(color: TodayColors.of(context).divider),
                            TextButton.icon(
                                onPressed: () => openPrivacyEmail(context),
                                icon: inkArt('mini-mail', 23),
                                label: const Text('starry202610@126.com',
                                    style: TextStyle(fontSize: 12))),
                            InkWell(
                                onTap: _openRepository,
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    child: Row(children: [
                                      Icon(Icons.code_rounded,
                                          size: 20,
                                          color:
                                              TodayColors.of(context).accent),
                                      const SizedBox(width: 9),
                                      Expanded(
                                          child: Text('Shy2593666979 / 星语',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: TodayColors.of(context)
                                                      .accent))),
                                      Icon(Icons.open_in_new_rounded,
                                          size: 15,
                                          color: TodayColors.of(context).accent)
                                    ])))
                          ])),
                  const SizedBox(height: 24),
                  Text('认真对待你的每一次表达。\n星语 · 在这里，慢慢聊',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11,
                          height: 1.8,
                          color: TodayColors.of(context).textSecondary))
                ]))
      ])),
      bottomNavigationBar: ApricotFooter(
          child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('我已了解，返回')))));
}

class PrivacyPolicyPage extends UserAgreementPage {
  const PrivacyPolicyPage({super.key}) : super(privacy: true);
}

Future<void> openPrivacyEmail(BuildContext context,
    {bool deletion = false}) async {
  try {
    await const MethodChannel('starry/device_tools')
        .invokeMethod<void>('openPrivacyEmail', {'deletion': deletion});
  } on Exception {
    await Clipboard.setData(const ClipboardData(text: 'starry202610@126.com'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开邮件应用，邮箱已复制：starry202610@126.com')));
  }
}
