import 'package:bingo/features/chat/presentation/widgets/message_time_divider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('conversation time uses the Beijing day and keeps minute padding', () {
    String label(String stamp) => formatMessageTime(
          DateTime.parse(stamp),
          now: DateTime.parse('2026-12-20T15:00:00Z'),
        );
    expect(label('2026-12-20T00:03:00Z'), '早上8:03');
    expect(label('2026-12-19T16:00:00Z'), '凌晨12:00');
    expect(label('2026-12-20T04:00:00Z'), '中午12:00');
    expect(label('2026-12-19T12:05:00Z'), '昨天 晚上8:05');
    expect(label('2026-12-14T06:00:00Z'), '周一 下午2:00');
    expect(label('2026-12-13T06:00:00Z'), '12月13日 下午2:00');
    expect(label('2025-10-08T02:00:00Z'), '2025年10月8日 上午10:00');
  });
}
