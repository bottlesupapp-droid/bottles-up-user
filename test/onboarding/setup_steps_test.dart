import 'dart:io';

import 'package:bottles_up_user/features/onboarding/screens/setup_steps_screen.dart';
import 'package:bottles_up_user/features/onboarding/setup_steps.dart';
import 'package:bottles_up_user/routing/app_router.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_website.dart';

// Who is shown the setup steps: only an account that has just been made, only once, and only on the way to the home screen.
void main() {
  final now = DateTime.utc(2027, 1, 10, 12);
  bool needs(String? createdAt, [Map<String, dynamic>? metadata]) => accountNeedsSetup(createdAt: createdAt, metadata: metadata, now: now);

  test('an account made in the last day does, an older one never', () {
    expect(needs('2027-01-10T11:59:00Z'), isTrue);
    expect(needs('2027-01-09T12:00:01Z'), isTrue);
    expect(needs('2027-01-09T12:00:00Z'), isFalse);
    expect(needs('2026-06-01T00:00:00Z'), isFalse);
    expect(needs(null), isFalse);
    expect(needs('yesterday'), isFalse);
  });

  test('an account marked as done does not, however new it is', () {
    expect(needs('2027-01-10T11:59:00Z', {setupDoneKey: true}), isFalse);
    expect(needs('2027-01-10T11:59:00Z', {setupDoneKey: false, 'name': 'Dana'}), isTrue);
  });

  test('once seen on this phone they do not come back, even if the mark could not be saved', () {
    User user(String id) => User(id: id, appMetadata: const {}, userMetadata: const {}, aud: 'authenticated', createdAt: '2027-01-10T11:00:00Z');
    withClock(Clock.fixed(now), () {
      final steps = SetupSteps();
      expect(steps.due(null), isFalse);
      expect(steps.due(user('u1')), isTrue);
      steps.markSeen('u1');
      expect(steps.due(user('u1')), isFalse);
      expect(steps.due(user('u2')), isTrue, reason: 'someone else who signs in on the same phone');
    });
  });

  test('the home screen is replaced by the steps; any other address opens as asked', () {
    String? go(String path, {bool due = true}) => setupStepsRedirect(uri: Uri.parse(path), due: due);
    expect(go('/home'), setupStepsPath);
    expect(go('/home?tab=1'), setupStepsPath);
    expect(go('/home', due: false), isNull);
    expect(go('/events/e1'), isNull);
    expect(go(setupStepsPath), isNull);
  });

  test('the app\'s router asks about the steps only after the profile is complete', () {
    final router = File('lib/routing/app_router.dart').readAsStringSync();
    expect(
      RegExp(r'return profileGateRedirect\([^;]*\) \?\?\s*setupStepsRedirect\(uri: state\.uri, due: setupSteps\.due\(Supabase\.instance\.client\.auth\.currentUser\)\);').hasMatch(router),
      isTrue,
    );
  });

  testWidgets('/welcome opens the steps', (tester) async {
    final site = FakeWebsite();
    final router = GoRouter(initialLocation: setupStepsPath, routes: appRoutes);
    await tester.pumpWidget(ProviderScope(overrides: [siteClientProvider.overrideWithValue(site.client)], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.byType(SetupStepsScreen), findsOneWidget);
  });
}
