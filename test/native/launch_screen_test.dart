import 'dart:convert';
import 'dart:io';

import 'package:bottles_up_user/features/splash/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The blank white screen before the splash (seen in the screen recordings of 1 Dec 2026): the native launch screens of iOS and Android did not match what the app painted next.
// These read the native files and keep their colour equal to the splash's (black, on a phone set to light and on one set to dark), so they cannot drift apart again.

String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

void main() {
  final black = hex(splashBackground);
  final dark = black;
  final light = black;

  test('the iOS launch screen takes its colour from the asset that has a light and a dark value, both the splash black', () {
    final xml = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
    expect(xml, contains('<color key="backgroundColor" name="LaunchBackground"/>'));
    expect(xml, contains('<namedColor name="LaunchBackground">'));
    // The colour the storyboard itself carries (used if the asset is missing) is black too.
    expect(RegExp(r'<namedColor name="LaunchBackground">\s*<color red="0" green="0" blue="0" alpha="1"').hasMatch(xml), isTrue);

    final set = jsonDecode(File('ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json').readAsStringSync()) as Map<String, dynamic>;
    final colours = (set['colors'] as List).cast<Map<String, dynamic>>();
    String of(Map<String, dynamic> entry) {
      final c = (entry['color'] as Map)['components'] as Map;
      return '#${[c['red'], c['green'], c['blue']].map((v) => (v as String).substring(2).toUpperCase()).join()}';
    }

    expect(black, '#000000');
    expect(of(colours.singleWhere((e) => e['appearances'] == null)), light);
    expect(of(colours.singleWhere((e) => e['appearances'] != null)), dark);
  });

  test('the Android launch screen has the splash black, on a phone set to light and on one set to dark', () {
    expect(File('android/app/src/main/res/values/colors.xml').readAsStringSync(), contains('<color name="launch_background">$light</color>'));
    expect(File('android/app/src/main/res/values-night/colors.xml').readAsStringSync(), contains('<color name="launch_background">$dark</color>'));
    for (final f in ['android/app/src/main/res/drawable/launch_background.xml', 'android/app/src/main/res/drawable-v21/launch_background.xml']) {
      final xml = File(f).readAsStringSync();
      expect(xml, contains('@color/launch_background'), reason: f);
      expect(xml, isNot(contains('@android:color/white')), reason: f);
      expect(xml, isNot(contains('?android:colorBackground')), reason: f);
    }
  });

  test('the window behind Flutter, in both Android themes, is the same colour, so nothing flashes between the splash and the first frame', () {
    for (final f in ['android/app/src/main/res/values/styles.xml', 'android/app/src/main/res/values-night/styles.xml']) {
      final xml = File(f).readAsStringSync();
      expect(RegExp(r'<style name="NormalTheme"[\s\S]*?</style>').firstMatch(xml)!.group(0), contains('@color/launch_background'), reason: f);
      expect(RegExp(r'<style name="LaunchTheme"[\s\S]*?</style>').firstMatch(xml)!.group(0), contains('@drawable/launch_background'), reason: f);
    }
  });
}
