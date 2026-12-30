import 'package:flutter_test/flutter_test.dart';
import 'package:starry/features/settings/presentation/settings_page.dart';

void main() {
  test('reads the official Android build number', () {
    expect(parseStarryBuild(200, '108'), 108);
    expect(parseStarryBuild(200, '999'), 999);
  });
  test('invalid or unsuccessful responses never advertise an update', () {
    for (final value in [null, '', '0', '-1', '1000', '108.apk']) {
      expect(() => parseStarryBuild(200, value), throwsFormatException);
    }
    expect(() => parseStarryBuild(302, '108'), throwsFormatException);
  });
}
