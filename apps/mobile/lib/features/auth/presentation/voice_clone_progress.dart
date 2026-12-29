import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

class VoiceCloneProgress extends StatelessWidget {
  const VoiceCloneProgress({required this.message, this.onReturn, super.key});

  final String message;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final stage = message.contains('上传') ||
            message.contains('等待') ||
            message.contains('准备录音')
        ? 0
        : message.contains('验证') || message.contains('试听')
            ? 2
            : 1;
    final steps = ['上传录音', '云端复刻', '验证音色'];
    final pct = stage == 0
        ? 0.28
        : stage == 1
            ? 0.72
            : 1.0;

    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('星语'),
        centerTitle: true,
        automaticallyImplyLeading: onReturn != null,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TodayPageHero(
                  subtitleSize: 18,
                  fontSize: 32,
                  top: 28,
                  title: '复刻进度',
                  subtitle: '正在为你复刻专属声音。',
                  bottom: 26,
                ),
                TodayGlassCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 128,
                        height: 128,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox.expand(
                              child: CircularProgressIndicator(
                                value: pct,
                                strokeWidth: 13,
                                strokeCap: StrokeCap.round,
                                color: c.primaryBg,
                                backgroundColor:
                                    c.isDark ? c.soft : const Color(0xFFDDE7F4),
                              ),
                            ),
                            Text(
                              '${(pct * 100).round()}%',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        '正在复刻声音…',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        message.isNotEmpty ? message : '任务仍在后台处理，可返回音色库查看。',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                          child: SizedBox(
                              width: 100,
                              child: LinearProgressIndicator(
                                  minHeight: 3,
                                  color: c.progressFill,
                                  backgroundColor: c.soft))),
                      const SizedBox(height: 16),
                      for (var index = 0; index < steps.length; index++)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: index < stage
                                        ? c.primaryBg
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: index <= stage
                                          ? c.primaryBg
                                          : c.textSecondary
                                              .withValues(alpha: 0.35),
                                      width: index == stage ? 2.5 : 1.6,
                                    ),
                                  ),
                                  child: index < stage
                                      ? const Center(
                                          child: TodayIcon(
                                            TodaySymbol.check,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                ),
                                if (index < steps.length - 1)
                                  Container(
                                    width: 2,
                                    height: 28,
                                    color: index < stage
                                        ? c.primaryBg.withValues(alpha: 0.5)
                                        : c.divider,
                                  ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      steps[index],
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      index < stage
                                          ? '已完成'
                                          : index == stage
                                              ? '正在处理中…'
                                              : '等待中',
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: onReturn == null
          ? null
          : ApricotFooter(
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: onReturn,
                  child: const Text('返回音色库'),
                ),
              ),
            ),
    );
  }
}
