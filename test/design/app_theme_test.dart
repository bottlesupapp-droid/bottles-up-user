import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The theme is built from the tokens, so the screens that use plain Material widgets (buttons, inputs, chips, sheets, switches) already look like the
// design. These tests pin the pieces a screen cannot restyle for itself.
void main() {
  final dark = AppTheme.darkTheme;
  final light = AppTheme.lightTheme;
  const t = BuTokens.dark;

  test('the dark theme is dark, Inter, and carries the tokens', () {
    expect(dark.brightness, Brightness.dark);
    expect(dark.useMaterial3, isTrue);
    expect(dark.extension<BuTokens>(), t);
    expect(dark.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(dark.scaffoldBackgroundColor, t.bg);
    expect(dark.colorScheme.primary, t.orange);
    expect(dark.colorScheme.surface, t.panel);
  });

  test('the light theme is the prototype\'s light look, built the same way', () {
    expect(light.brightness, Brightness.light);
    expect(light.extension<BuTokens>(), BuTokens.light);
    expect(light.scaffoldBackgroundColor, BuTokens.light.bg);
    // Screens use `primary` for words, so it is the deeper orange on light; the filled buttons keep the brand orange with near-black on it.
    expect(light.colorScheme.primary, BuTokens.light.orangeText);
    expect(light.colorScheme.onPrimary, Colors.white);
    expect(light.colorScheme.error, BuTokens.light.red);
    expect(light.filledButtonTheme.style!.backgroundColor!.resolve({}), BuTokens.light.orange);
    expect(light.filledButtonTheme.style!.foregroundColor!.resolve({}), BuTokens.light.onOrange);
    expect(AppTheme.darkTheme.colorScheme.primary, BuTokens.dark.orange);
    expect(AppTheme.darkTheme.colorScheme.onPrimary, BuTokens.dark.onOrange);
    // The clock and battery: dark on a light page, light on a dark one.
    expect(AppTheme.statusBar(Brightness.light).statusBarIconBrightness, Brightness.dark);
    expect(AppTheme.statusBar(Brightness.dark).statusBarIconBrightness, Brightness.light);
  });

  test('buttons: orange with near-black text, 13-point corners, outlined secondary', () {
    final filled = dark.filledButtonTheme.style!;
    expect(filled.backgroundColor!.resolve({}), t.orange);
    expect(filled.foregroundColor!.resolve({}), t.onOrange);
    expect(filled.backgroundColor!.resolve({WidgetState.disabled}), t.raised);
    final shape = filled.shape!.resolve({}) as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(BuRadius.control));
    final elevated = dark.elevatedButtonTheme.style!;
    expect(elevated.backgroundColor!.resolve({}), t.orange);
    expect(elevated.foregroundColor!.resolve({}), t.onOrange);
    final outlined = dark.outlinedButtonTheme.style!;
    expect(outlined.side!.resolve({})!.color, t.line);
    expect(outlined.foregroundColor!.resolve({}), t.ink);
  });

  test('inputs: a panel fill, a line outline, an orange outline when focused, a red one on error', () {
    final d = dark.inputDecorationTheme;
    expect(d.filled, isTrue);
    expect(d.fillColor, t.panel);
    expect((d.enabledBorder as OutlineInputBorder).borderSide.color, t.line);
    expect((d.focusedBorder as OutlineInputBorder).borderSide.color, t.orange);
    expect((d.errorBorder as OutlineInputBorder).borderSide.color, t.red);
    expect((d.enabledBorder as OutlineInputBorder).borderRadius, BorderRadius.circular(BuRadius.control));
  });

  test('chips are outlined pills and the selected one is filled orange with near-black text, as in the prototype', () {
    final c = dark.chipTheme;
    expect(c.shape, isA<StadiumBorder>());
    expect(c.side!.color, t.line);
    expect(c.selectedColor, t.orange);
    expect(c.secondaryLabelStyle!.color, t.onOrange);
    expect(c.showCheckmark, isFalse);
  });

  test('cards are outlined panels with 16-point corners and no shadow', () {
    final c = dark.cardTheme;
    expect(c.color, t.panel);
    expect(c.elevation, 0);
    final shape = c.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(BuRadius.card));
    expect(shape.side.color, t.hairline);
  });

  test('sheets have 23-point top corners and a drag handle; dialogs are panels', () {
    final s = dark.bottomSheetTheme;
    expect(s.backgroundColor, t.panel);
    expect(s.showDragHandle, isTrue);
    expect((s.shape! as RoundedRectangleBorder).borderRadius, const BorderRadius.vertical(top: Radius.circular(BuRadius.sheet)));
    expect(dark.dialogTheme.backgroundColor, t.panel);
  });

  test('switches and checkboxes turn orange when on', () {
    expect(dark.switchTheme.trackColor!.resolve({WidgetState.selected}), t.orange);
    expect(dark.switchTheme.trackColor!.resolve({}), t.raised);
    expect(dark.checkboxTheme.fillColor!.resolve({WidgetState.selected}), t.orange);
    expect(dark.radioTheme.fillColor!.resolve({WidgetState.selected}), t.orange);
  });

  test('the snackbar is the prototype\'s toast: light text panel on the dark page', () {
    expect(dark.snackBarTheme.backgroundColor, t.ink);
    expect(dark.snackBarTheme.behavior, SnackBarBehavior.floating);
  });

  test('the type scale: headings are heavy (700 to 800) with tight tracking, body text is the soft grey and captions are muted', () {
    final x = dark.textTheme;
    expect(x.displayMedium!.fontWeight, FontWeight.w800);
    expect(x.displayMedium!.fontSize, 29);
    expect(x.displayMedium!.letterSpacing, lessThan(0));
    expect(x.titleLarge!.fontSize, 17); // .topbar-title
    expect(x.titleLarge!.fontWeight, FontWeight.w700);
    expect(x.bodyMedium!.color, t.soft);
    expect(x.bodySmall!.color, t.muted);
    expect(x.titleLarge!.color, t.ink);
  });

  test('the sizes a screen already depends on did not move (so no layout shifts)', () {
    final x = dark.textTheme;
    expect(x.displayLarge!.fontSize, 32);
    expect(x.displaySmall!.fontSize, 24);
    expect(x.headlineLarge!.fontSize, 22);
    expect(x.headlineMedium!.fontSize, 20);
    expect(x.headlineSmall!.fontSize, 18);
    expect(x.bodyLarge!.fontSize, 16);
    expect(x.bodyMedium!.fontSize, 14);
    expect(x.bodySmall!.fontSize, 12);
    expect(x.labelSmall!.fontSize, 11);
  });

  testWidgets('a plain FilledButton, TextField and Chip render in the design\'s colours', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark,
      home: Scaffold(
        body: Column(children: [
          FilledButton(onPressed: () {}, child: const Text('Book')),
          const TextField(decoration: InputDecoration(labelText: 'Email')),
          const Chip(label: Text('Rooftop')),
        ]),
      ),
    ));
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.style, isNull, reason: 'the colours come from the theme, not from the screen');
    final material = tester.widget<Material>(find.descendant(of: find.byType(FilledButton), matching: find.byType(Material)).first);
    expect(material.color, t.orange);
    final text = tester.widget<DefaultTextStyle>(find.descendant(of: find.byType(FilledButton), matching: find.byType(DefaultTextStyle)).first);
    expect(text.style.color, t.onOrange);
  });
}
