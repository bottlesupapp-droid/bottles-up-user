import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The iPhone build of `master` could not compile: SceneDelegate.swift still imported StripeCore after the Stripe plugin was removed (payments go through the website's page). Nothing in
// the Dart tests compiles Swift, so this reads the files: while the app has no Stripe package, its iOS code must not use one. If a Stripe plugin is ever added again, this stops applying.

void main() {
  test('the iOS code does not use a Stripe SDK the app does not have', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    if (RegExp(r'^\s+\w*stripe\w*:', multiLine: true).hasMatch(pubspec)) return;

    final swift = Directory('ios/Runner').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.swift')).toList();
    expect(swift.map((f) => f.uri.pathSegments.last), contains('SceneDelegate.swift'));
    for (final file in swift) {
      final source = file.readAsStringSync();
      expect(source, isNot(matches(RegExp(r'^\s*import\s+Stripe', multiLine: true))), reason: file.path);
      expect(source, isNot(contains('StripeAPI')), reason: file.path);
    }
  });
}
