import 'package:starry/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('companion actions share the accent surface and existing shape', () {
    for (final height in [54.0, 56.0]) {
      final style = companionActionButtonStyle(height: height);
      expect(style.backgroundColor!.resolve({}),
          StarryPalette.companionActionSurface);
      expect(
          style.foregroundColor!.resolve({}), StarryPalette.companionActionInk);
      expect(style.side!.resolve({}),
          const BorderSide(color: StarryPalette.companionActionBorder));
      expect(style.shape!.resolve({}), isA<StadiumBorder>());
      expect(style.minimumSize!.resolve({}), Size(0, height));
      expect(style.backgroundColor!.resolve({WidgetState.disabled}), isNull);
    }
  });

  test('accent actions and supporting text remain readable on their surfaces',
      () {
    double contrast(Color a, Color b) {
      final one = a.computeLuminance(), two = b.computeLuminance();
      return ((one > two ? one : two) + .05) / ((one < two ? one : two) + .05);
    }

    expect(
        contrast(Colors.white, StarryPalette.primary), greaterThanOrEqualTo(3));
    expect(contrast(Colors.white, StarryPalette.primaryText),
        greaterThanOrEqualTo(4.5));
    expect(contrast(StarryPalette.muted, StarryPalette.surface),
        greaterThanOrEqualTo(4.5));
    expect(
        contrast(StarryPalette.ink, StarryPalette.ice), greaterThanOrEqualTo(7));
  });

  test('system font theme keeps platform families with a shared text hierarchy',
      () {
    final theme = buildStarryTheme();
    final baseline = ThemeData(
      colorScheme: theme.colorScheme,
      useMaterial3: true,
    );

    expect(theme.textTheme.bodyMedium?.fontFamily,
        baseline.textTheme.bodyMedium?.fontFamily);
    expect(theme.textTheme.titleLarge?.fontFamily,
        baseline.textTheme.titleLarge?.fontFamily);
    expect(theme.primaryTextTheme.bodyMedium?.fontFamily,
        baseline.primaryTextTheme.bodyMedium?.fontFamily);
    expect(theme.appBarTheme.titleTextStyle?.fontFamily, isNull);
    expect(theme.dialogTheme.titleTextStyle?.fontFamily, isNull);
    expect(theme.dialogTheme.contentTextStyle?.fontFamily, isNull);
    expect(theme.textTheme.bodyMedium?.fontSize, 14);
    expect(theme.textTheme.bodyMedium?.fontWeight, FontWeight.w400);
    expect(theme.textTheme.titleLarge?.fontSize, 18);
    expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w600);
    expect(theme.colorScheme.primary, StarryPalette.blue);
    expect(theme.scaffoldBackgroundColor, StarryPalette.ice);
  });

  testWidgets('mint pages and plain text inherit the system font',
      (tester) async {
    late ThemeData mint;

    await tester.pumpWidget(MaterialApp(
      theme: buildStarryTheme(),
      home: Builder(builder: (context) {
        mint = buildMintTheme(context);
        return Theme(
          data: mint,
          child: const Scaffold(
            body: Text('今天想聊点什么？', style: TextStyle(fontSize: 16)),
          ),
        );
      }),
    ));

    final text = tester.widget<RichText>(find.byType(RichText).first);
    final expectedFamily =
        ThemeData(useMaterial3: true).textTheme.bodyMedium?.fontFamily;
    expect(text.text.style?.fontFamily, expectedFamily);
    expect(mint.textTheme.bodyMedium?.fontFamily, expectedFamily);
    expect(mint.colorScheme.primary, StarryPalette.mintPrimary);
  });
}
