import 'dart:io';

import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/shared/widgets/flyer.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// The app shows the light or the dark look according to the phone's own setting. Pages that show a picture or a video on black stay dark either way.
void main() {
  test('the app is given both looks and follows the phone unless the person chose one', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('theme: AppTheme.lightTheme,'));
    expect(main, contains('darkTheme: AppTheme.darkTheme,'));
    expect(main, contains('themeMode: ref.watch(appearanceProvider),'));
    expect(main, contains('AppTheme.statusBar(Theme.of(context).brightness)'));
  });

  testWidgets('changing the phone\'s setting changes the look, and a page that is always dark does not change', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    late BuildContext page, black;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: Builder(builder: (c) {
        page = c;
        return BuAlwaysDark(child: Builder(builder: (c) {
          black = c;
          return const SizedBox();
        }));
      }),
    ));
    expect(page.bu.bg, BuTokens.light.bg);
    expect(Theme.of(black).brightness, Brightness.dark);
    expect(black.bu.ink, BuTokens.dark.ink);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(page.bu.bg, BuTokens.dark.bg);
    expect(black.bu.ink, BuTokens.dark.ink);
  });

  testWidgets('on a phone set to light, the full-screen flyer keeps a light close button on black and light clock and battery', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const FlyerViewerScreen(url: '')));
    await tester.pump();
    final icon = tester.element(find.descendant(of: find.byKey(const Key('flyer-close')), matching: find.byType(Icon)));
    expect(IconTheme.of(icon).color!.computeLuminance(), greaterThan(0.5), reason: 'a dark cross on black cannot be seen');
    final regions = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>));
    expect(regions.last.value.statusBarIconBrightness, Brightness.light);
  });
}
