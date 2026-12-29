import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';

class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage({
    required this.gateway,
    required this.onDeleted,
    this.maskedPhone,
    super.key,
  });

  final AccountDeletionGateway gateway;
  final String? maskedPhone;
  final Future<void> Function() onDeleted;

  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  bool _acknowledged = false;
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    final confirmed = await showStarryConfirmDialog(
      context,
      title: widget.maskedPhone?.isNotEmpty == true
          ? '注销账号 ${widget.maskedPhone}？'
          : '确认注销账号？',
      message: '账号、对话与自定义搭子将被删除，注销后无法恢复。',
      cancelLabel: '暂不注销',
      confirmLabel: '永久注销账号',
      destructive: true,
    );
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
    ('搭子与声音', '我的搭子和创建的音色'),
    ('对话与长期记忆', '聊天记录和记忆'),
    ('陪伴记录与提醒', '小记、约定和提醒'),
    ('账号与个人资料', '昵称、生日、头像与登录会话将被删除'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return PopScope(
      canPop: !_deleting,
      child: ApricotScaffold(
        appBar: AppBar(title: const Text('注销账号'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
          children: [
            const TodayPageHero(
              fontSize: 32,
              subtitleSize: 18,
              top: 16,
              title: '确认注销账号？',
              subtitle: '注销后，账号将永久删除，无法恢复。',
              bottom: 16,
            ),
            TodayGlassCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '注意事项',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < _impacts.length; i++)
                    ApricotRow(
                      title: _impacts[i].$1,
                      leading: inkArt(
                          const [
                            'people',
                            'mini-bubble',
                            'mini-microphone',
                            'tab4'
                          ][i % 4],
                          29),
                      subtitle: _impacts[i].$2,
                      showChevron: false,
                      showDivider: i < _impacts.length - 1,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: TextStyle(color: c.danger)),
              ),
            CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: c.primaryBg,
              checkColor: c.primaryFg,
              value: _acknowledged,
              onChanged: _deleting
                  ? null
                  : (value) => setState(() => _acknowledged = value ?? false),
              title: Text(
                '我已了解注销后的影响',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: c.isDark ? c.textSecondary : const Color(0xFF263E5E),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: ApricotFooter(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed:
                      _deleting ? null : () => Navigator.of(context).pop(),
                  child: const Text('保留账号，返回'),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _acknowledged && !_deleting ? _delete : null,
                child: _deleting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        '确认注销',
                        style: TextStyle(
                          fontSize: 16,
                          color: _acknowledged
                              ? c.danger
                              : c.danger.withValues(alpha: 0.4),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
