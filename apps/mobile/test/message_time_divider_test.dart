import 'package:starry/features/chat/presentation/widgets/message_time_divider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('message time typography in $brightness', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(body: MessageTimeDivider(value: DateTime.utc(2026))),
      ));
      final style = tester.widget<Text>(find.byType(Text)).style!;
      expect(style.fontSize, 13);
      expect(style.fontWeight, FontWeight.w400);
      if (brightness == Brightness.light) {
        expect(style.color, const Color(0xFF415B78));
      }
      expect(find.byType(Container), findsNothing);
    });
  }

  test('conversation time uses the Beijing day and keeps minute padding', () {
    String label(String stamp) => formatMessageTime(
          DateTime.parse(stamp),
          now: DateTime.parse('2026-12-20T15:00:00Z'),
        );
    expect(label('2026-12-20T00:03:00Z'), '08:03');
    expect(label('2026-12-19T16:00:00Z'), '00:00');
    expect(label('2026-12-20T04:00:00Z'), '12:00');
    expect(label('2026-12-19T12:05:00Z'), '昨天 20:05');
    expect(label('2026-12-14T06:00:00Z'), '周一 14:00');
    expect(label('2026-12-13T06:00:00Z'), '12月13日 14:00');
    expect(label('2025-10-08T02:00:00Z'), '2025年10月8日 10:00');
  });
}
