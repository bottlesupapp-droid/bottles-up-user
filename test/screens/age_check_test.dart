import 'dart:io';

import 'package:bottles_up_user/core/age/age_signal.dart';
import 'package:bottles_up_user/core/age/social_age.dart';
import 'package:bottles_up_user/features/social/widgets/age_check.dart';
import 'package:bottles_up_user/features/social/widgets/social_entry_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_website.dart';
import '../support/pump_social.dart';

// The social side is for people whose phone says they are 18 or over. What matters: it is closed until the phone says so, on every way in; only
// the answer is kept; and someone found old enough before is asked again at the next start.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late FakeWebsite site;
  late List<MethodCall> asked;

  /// What the phone answers next.
  void phone(String? answer) => messenger.setMockMethodCallHandler(AgeSignal.channel, (call) async {
        asked.add(call);
        return answer;
      });

  setUp(() {
    site = FakeWebsite();
    asked = [];
    SharedPreferences.setMockInitialValues({});
    phone('adult');
  });
  tearDown(() => messenger.setMockMethodCallHandler(AgeSignal.channel, null));

  // Every social part switched on, so that only the age answer stands in the way.
  const everything = {'social': true, 'inbox': true, 'reels': true, 'members_only': true, 'jobs': true, 'venue_hire': true, 'marketplace': true, 'creator_earnings': true, 'referrals': true};

  Future<void> open(WidgetTester tester, String location, {Widget? home}) async {
    await openSocial(tester, site, location, adult: false, home: home, features: everything);
    await tester.pumpAndSettle();
  }

  Future<void> check(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('age-check')));
    await tester.tap(find.byKey(const Key('age-check')));
    await tester.pumpAndSettle();
  }

  group('asking the phone', () {
    test('reads each answer, and anything else as a failure', () async {
      for (final (said, answer) in [('adult', AgeAnswer.adult), ('underage', AgeAnswer.underage), ('notShared', AgeAnswer.notShared), ('unavailable', AgeAnswer.unavailable), ('failed', AgeAnswer.failed), ('eh', AgeAnswer.failed), (null, AgeAnswer.failed)]) {
        phone(said);
        expect(await const AgeSignal().ask(18), answer, reason: '$said');
      }
      expect(asked.first.method, 'ask');
      expect(asked.first.arguments, {'minimumAge': 18});
    });

    test('a phone with no such part cannot answer, and an error is a failure', () async {
      messenger.setMockMethodCallHandler(AgeSignal.channel, null);
      expect(await const AgeSignal().ask(18), AgeAnswer.unavailable);
      messenger.setMockMethodCallHandler(AgeSignal.channel, (_) async => throw PlatformException(code: 'x'));
      expect(await const AgeSignal().ask(18), AgeAnswer.failed);
    });

    test('only "yes, old enough" is remembered, per account', () async {
      const memory = AgeMemory();
      await memory.remember('u1', true);
      expect(await memory.confirmed('u1'), isTrue);
      expect(await memory.confirmed('u2'), isFalse);
      await memory.remember('u1', false);
      expect(await memory.confirmed('u1'), isFalse);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });
  });

  group('the way in', () {
    testWidgets('the profile tab asks for the check instead of showing the social side', (tester) async {
      await open(tester, '/', home: const SocialEntryCard());
      expect(find.byKey(const Key('age-card')), findsOneWidget);
      expect(find.byKey(const Key('social-entry')), findsNothing);
      expect(asked, isEmpty, reason: 'the phone is asked only when the person chooses to');

      await check(tester);
      expect(find.byKey(const Key('social-entry')), findsOneWidget);
      expect(find.byKey(const Key('age-card')), findsNothing);
      expect(asked, hasLength(1));
    });

    for (final (said, words) in [
      ('underage', 'Social is only for people 18 and over.'),
      ('notShared', 'Your age was not shared, so social stays closed.'),
      ('unavailable', 'Your phone could not share an age range.'),
      ('failed', 'We could not check just now.'),
    ]) {
      testWidgets('stays closed when the phone says "$said", and says why', (tester) async {
        phone(said);
        await open(tester, '/', home: const SocialEntryCard());
        await check(tester);
        expect(tester.widget<Text>(find.byKey(const Key('age-answer'))).data, startsWith(words));
        expect(find.byKey(const Key('social-entry')), findsNothing);
      });
    }

    // A link or a notification must not get round it.
    for (final path in ['/feed', '/inbox', '/people', '/u/someone', '/post/p1', '/reels', '/create', '/me/setup', '/me/business/new', '/explore', '/jobs', '/jobs/j1', '/me/jobs/new', '/me/hires', '/hires/h1', '/hiring/r1', '/hiring/bookings/b1', '/pros/p1/request', '/me/members', '/notifications', '/me/settings', '/tip/p1']) {
      testWidgets('$path asks for the check first', (tester) async {
        await open(tester, path);
        expect(find.byKey(const Key('age-card')), findsOneWidget);
        expect(site.rpcRequests.map((r) => r.name).toSet().difference({'site_features', 'profile_my_profiles'}), isEmpty, reason: 'nothing social was read');
      });
    }

    testWidgets('with social switched off nothing about age is shown or asked', (tester) async {
      await openSocial(tester, site, '/', adult: false, home: const SocialEntryCard(), features: const {'social': false});
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age-card')), findsNothing);
      expect(asked, isEmpty);
    });
  });

  group('the next start', () {
    Future<SocialAge> start(WidgetTester tester) async {
      final age = SocialAge(const AgeSignal(), const AgeMemory(), 'u1');
      addTearDown(age.dispose);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      return age;
    }

    testWidgets('someone never asked is not asked now', (tester) async {
      final age = await start(tester);
      // ignore: invalid_use_of_protected_member
      expect((age.state.confirmed, age.state.restoring), (false, false));
      expect(asked, isEmpty);
    });

    for (final (said, open) in [('adult', true), ('unavailable', true), ('failed', true), ('underage', false), ('notShared', false)]) {
      testWidgets('someone found old enough before is asked again; "$said" leaves it ${open ? 'open' : 'closed'}', (tester) async {
        SharedPreferences.setMockInitialValues({'social_age_ok_u1': true});
        phone(said);
        final age = await start(tester);
        expect(asked, hasLength(1));
        // ignore: invalid_use_of_protected_member
        expect(age.state.confirmed, open);
        expect(await const AgeMemory().confirmed('u1'), open);
      });
    }
  });

  test('both phones have the native part, and the app has what each needs', () {
    String read(String path) => File(path).readAsStringSync();
    final dart = AgeSignal.channel.name;
    expect(read('ios/Runner/AppDelegate.swift'), contains('"$dart"'));
    expect(read('android/app/src/main/kotlin/com/bottlesup/user/MainActivity.kt'), contains('"$dart"'));
    expect(read('ios/Runner/Runner.entitlements'), contains('com.apple.developer.declared-age-range'));
    expect(read('android/app/build.gradle.kts'), contains('com.google.android.play:age-signals:'));
    expect(socialMinimumAge, 18);
    expect(ageAnswerMessage(AgeAnswer.underage), contains('18'));
  });
}
