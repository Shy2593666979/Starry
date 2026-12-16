import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bingo/features/auth/presentation/legal_document_data.dart';

class UserAgreementPage extends StatefulWidget {
  const UserAgreementPage({this.privacy = false, super.key});
  final bool privacy;

  @override
  State<UserAgreementPage> createState() => _UserAgreementPageState();
}

class _UserAgreementPageState extends State<UserAgreementPage> {
  static const _device = MethodChannel('bingo/device_tools');
  static const _repository = 'https://github.com/Shy2593666979/Bingo';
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
          style: const TextStyle(
              fontSize: 14, height: 1.9, color: BingoPalette.muted)));

  Widget _privacySection(int index) {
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
                color: Colors.white,
                border: Border.all(color: ApricotScaffold.paper),
                borderRadius: BorderRadius.circular(14)),
            child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                initiallyExpanded: provider.$1.startsWith('Yukisbox'),
                title: Text(provider.$1,
                    style: const TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: BingoPalette.primary)),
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
        title: Text(widget.privacy ? '隐私政策' : '用户协议',
            style: const TextStyle(fontSize: 18)),
      ),
      body: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: ApricotPanel(
                featured: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 21),
                child: Column(children: [
                  Text(widget.privacy ? '把隐私，说清楚' : '遇见之前的小约定',
                      style: ApricotScaffold.h1Style),
                  const SizedBox(height: 8),
                  Text(
                      widget.privacy
                          ? '哪些信息会被使用，为什么需要它们，\n以及你可以如何管理自己的资料。'
                          : '感谢你来到 Bingo。开始陪伴之前，\n请花一点时间了解我们的服务与使用边界。',
                      textAlign: TextAlign.center,
                      style: ApricotScaffold.smallStyle),
                ]))),
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 12, runSpacing: 6, children: [
                    for (var index = 0; index < _sections.length; index++)
                      ApricotChip(
                          label:
                              '${(index + 1).toString().padLeft(2, '0')}  ${_sections[index].$1}',
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          onTap: () => Scrollable.ensureVisible(
                              _sectionKeys[index].currentContext!,
                              duration: const Duration(milliseconds: 280)))
                  ]),
                  const SizedBox(height: 14),
                  for (var index = 0; index < _sections.length; index++)
                    Padding(
                        key: _sectionKeys[index],
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ApricotPanel(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Text(
                                        '${index + 1}　${_sections[index].$1}',
                                        style: ApricotScaffold.h2Style),
                                  ]),
                                  if (widget.privacy)
                                    _privacySection(index)
                                  else ...[
                                    _paragraph(_sections[index].$2),
                                    _paragraph(_sections[index].$3),
                                  ],
                                  if (!widget.privacy && index == 5)
                                    TextButton(
                                        onPressed: () => Navigator.of(context)
                                            .push<void>(MaterialPageRoute(
                                                builder: (_) =>
                                                    const PrivacyPolicyPage())),
                                        child: const Text('查看隐私政策'))
                                ]))),
                  Container(
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [ApricotScaffold.paper, Colors.white]),
                          border: Border.all(color: ApricotScaffold.paper),
                          borderRadius: BorderRadius.circular(21)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                      color: ApricotScaffold.paper,
                                      borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Icons.code_rounded,
                                      color: BingoPalette.primary, size: 22)),
                              const SizedBox(width: 11),
                              const Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text('项目创作者',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: BingoPalette.muted)),
                                    SizedBox(height: 4),
                                    Text('田明广',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600)),
                                    SizedBox(height: 2),
                                    Text('Mingguang.Tian',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: BingoPalette.muted))
                                  ]))
                            ]),
                            _paragraph(
                                '把陪伴变成一个名字、一种性格、一个熟悉的声音。感谢每一个愿意体验和提出建议的人。'),
                            const SizedBox(height: 12),
                            const Divider(color: BingoPalette.line),
                            TextButton.icon(
                                onPressed: () => openPrivacyEmail(context),
                                icon: const Icon(Icons.mail_outline_rounded,
                                    size: 18),
                                label: const Text('bingo202610@126.com',
                                    style: TextStyle(fontSize: 12))),
                            InkWell(
                                onTap: _openRepository,
                                borderRadius: BorderRadius.circular(10),
                                child: const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 10),
                                    child: Row(children: [
                                      Icon(Icons.code_rounded,
                                          size: 20,
                                          color: BingoPalette.primary),
                                      SizedBox(width: 9),
                                      Expanded(
                                          child: Text('Shy2593666979 / Bingo',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      BingoPalette.primary))),
                                      Icon(Icons.open_in_new_rounded,
                                          size: 15, color: BingoPalette.primary)
                                    ])))
                          ])),
                  const SizedBox(height: 24),
                  const Text('认真对待你的每一次表达。\nBingo · 在这里，慢慢聊',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11, height: 1.8, color: BingoPalette.muted))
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
    await const MethodChannel('bingo/device_tools')
        .invokeMethod<void>('openPrivacyEmail', {'deletion': deletion});
  } on Exception {
    await Clipboard.setData(const ClipboardData(text: 'bingo202610@126.com'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开邮件应用，邮箱已复制：bingo202610@126.com')));
  }
}
