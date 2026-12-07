import 'dart:io';

import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The blank white screen before the splash (seen in the screen recordings of 1 Dec 2026): the native launch screens of iOS and Android were white, the splash paints the theme's surface colour.
// These read the native files and keep their colour equal to the one the splash paints, so the two cannot drift apart again.

int channel(double v) => (v * 255).round();

void main() {
  final surface = AppTheme.darkTheme.colorScheme.surface;
  final hex = '#${(surface.toARGB32() & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

  test('the iOS launch screen is the splash colour, not white', () {
    final xml = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
    final m = RegExp(r'<color key="backgroundColor" red="([\d.]+)" green="([\d.]+)" blue="([\d.]+)"').firstMatch(xml)!;
    final rgb = [for (var i = 1; i <= 3; i++) channel(double.parse(m.group(i)!))];
    expect(rgb, [(surface.r * 255).round(), (surface.g * 255).round(), (surface.b * 255).round()]);
    expect(rgb, isNot([255, 255, 255]));
  });

  test('the Android launch screen, in both versions of the drawable, is the splash colour', () {
    expect(File('android/app/src/main/res/values/colors.xml').readAsStringSync(), contains('<color name="launch_background">$hex</color>'));
    for (final f in ['android/app/src/main/res/drawable/launch_background.xml', 'android/app/src/main/res/drawable-v21/launch_background.xml']) {
      final xml = File(f).readAsStringSync();
      expect(xml, contains('@color/launch_background'), reason: f);
      expect(xml, isNot(contains('@android:color/white')), reason: f);
      expect(xml, isNot(contains('?android:colorBackground')), reason: f);
    }
  });

  test('the window behind Flutter, in the light and the night theme of Android, is the same colour, so nothing flashes white between the splash and the first frame', () {
    for (final f in ['android/app/src/main/res/values/styles.xml', 'android/app/src/main/res/values-night/styles.xml']) {
      final xml = File(f).readAsStringSync();
      expect(RegExp(r'<style name="NormalTheme"[\s\S]*?</style>').firstMatch(xml)!.group(0), contains('@color/launch_background'), reason: f);
      expect(RegExp(r'<style name="LaunchTheme"[\s\S]*?</style>').firstMatch(xml)!.group(0), contains('@drawable/launch_background'), reason: f);
    }
  });
}
