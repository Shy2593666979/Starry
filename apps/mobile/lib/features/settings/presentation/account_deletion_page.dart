import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/widgets/bingo_confirm_dialog.dart';
import 'package:bingo/features/chat/data/chat_gateway.dart';
import 'package:bingo/features/settings/presentation/account_deletion_icon.dart';
import 'package:flutter/material.dart';

class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage(
      {required this.gateway, required this.onDeleted, super.key});
  final AccountDeletionGateway gateway;
  final Future<void> Function() onDeleted;

  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  bool _acknowledged = false;
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    final confirmed = await showBingoConfirmDialog(context,
        title: '确认注销账号？',
        message: '账号、对话与自定义搭子将被删除，注销后无法恢复。',
        cancelLabel: '暂不注销',
        confirmLabel: '确认注销',
        icon: Icons.person_off_outlined,
        destructive: true);
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.gateway.deleteAccount();
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = error is ApiException ? error.message : '注销失败，请稍后重试';
        });
      }
      return;
    }
    await widget.onDeleted();
  }

  static const _impacts = [
    (Icons.person_outline_rounded, '账号与个人资料', '注销后无法继续登录，昵称、生日、头像与登录会话将被删除。'),
    (
      Icons.chat_bubble_outline_rounded,
      '对话与长期记忆',
      '账号下的聊天、图片、位置消息及长期记忆将被删除，不再用于后续陪伴。'
    ),
    (Icons.graphic_eq_rounded, '搭子与声音', '自定义搭子将被删除，复刻音色停止使用，并提交声音服务清理。'),
    (
      Icons.favorite_border_rounded,
      '陪伴记录与提醒',
      '本机的小记、约定与聊天缓存将被清理。手机系统中已创建的闹钟，请在系统闹钟中自行管理。'
    ),
  ];

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_deleting,
      child: ApricotScaffold(
        appBar: AppBar(title: const Text('注销账号'), centerTitle: true),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              ApricotPanel(
                  featured: true,
                  padding: const EdgeInsets.symmetric(
                      vertical: 21, horizontal: 16),
                  child: Column(children: [
                    Container(
                        width: 60,
                        height: 60,
                        decoration: const BoxDecoration(
                            color: ApricotScaffold.softApricot,
                            shape: BoxShape.circle),
                        child: const Center(child: AccountDeletionIcon(size: 28))),
                    const SizedBox(height: 12),
                    const Text('确定要注销吗？', style: ApricotScaffold.h1Style),
                    const SizedBox(height: 6),
                    const Text('这不是退出登录。注销处理完成后，原账号与相关内容将无法恢复。',
                        textAlign: TextAlign.center,
                        style: ApricotScaffold.smallStyle),
                  ])),
              const SizedBox(height: 12),
              ApricotPanel(
                  child: Column(children: [
                for (var i = 0; i < _impacts.length; i++)
                  ApricotRow(
                      title: _impacts[i].$2,
                      subtitle: _impacts[i].$3,
                      leading: ApricotCircleIcon(_impacts[i].$1),
                      showChevron: false,
                      showDivider: i < _impacts.length - 1),
              ])),
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_error!,
                        style: const TextStyle(color: ApricotScaffold.danger))),
              CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: ApricotScaffold.accent,
                  value: _acknowledged,
                  onChanged: _deleting
                      ? null
                      : (value) =>
                          setState(() => _acknowledged = value ?? false),
                  title: const Text('我已了解注销后的影响',
                      style: ApricotScaffold.smallStyle)),
            ]),
        bottomNavigationBar: ApricotFooter(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: _acknowledged && !_deleting ? _delete : null,
                  child: _deleting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('注销账号'))),
          const SizedBox(height: 4),
          TextButton(
              onPressed: _deleting ? null : () => Navigator.of(context).pop(),
              child: const Text('保留账号，返回', style: ApricotScaffold.smallStyle)),
        ])),
      ));
}
