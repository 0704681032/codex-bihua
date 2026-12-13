import 'package:bihua/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The style a `Text` actually ends up with: the nearest `DefaultTextStyle`.
TextStyle _effectiveStyle(WidgetTester tester, String text) => tester
    .widget<DefaultTextStyle>(
      find.ancestor(of: find.text(text), matching: find.byType(DefaultTextStyle)).first,
    )
    .style;

void main() {
  test('every text theme style carries the bundled font', () {
    final theme = buildAppTheme();
    final textTheme = theme.textTheme;

    for (final style in <TextStyle?>[
      textTheme.bodyLarge,
      textTheme.bodyMedium,
      textTheme.titleLarge,
      textTheme.titleMedium,
      textTheme.labelLarge,
    ]) {
      expect(style!.fontFamily, appFontFamily);
    }
  });

  testWidgets('app bar titles use the bundled font', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(appBar: AppBar(title: const Text('丈的笔顺详情'))),
      ),
    );

    // The app bar installs this style as the default without merging in the
    // theme's fontFamily. Without it the title falls back to the engine's
    // default font, which on the web means downloading a Chinese font from
    // the network — and a blank title when that fails.
    final style = _effectiveStyle(tester, '丈的笔顺详情');
    expect(style.fontFamily, appFontFamily);
    expect(style.fontWeight, FontWeight.w700);
  });

  testWidgets('snack bars use the bundled font', (tester) async {
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        scaffoldMessengerKey: messengerKey,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    messengerKey.currentState!
      .showSnackBar(const SnackBar(content: Text('字库中暂未收录该汉字')));
    await tester.pump();

    final style = _effectiveStyle(tester, '字库中暂未收录该汉字');
    expect(style.fontFamily, appFontFamily);
    expect(style.color, AppPalette.white);
  });
}
