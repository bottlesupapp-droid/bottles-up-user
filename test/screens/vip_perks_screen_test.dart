import 'package:bottles_up_user/features/main_navigation/screens/main_navigation_screen.dart';
import 'package:bottles_up_user/features/vip/screens/vip_perks_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/vip_models_test.dart' show membership;
import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

void main() {
  late FakeWebsite site;

  setUp(() => site = FakeWebsite());

  Future<void> open(WidgetTester tester) async {
    await pumpSite(tester, const VipPerksScreen(), site: site, settle: false);
    await settleCalls(tester);
  }

  String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('shows each venue with its perks and what is left', (tester) async {
    site.rpcs['vip_mine'] = (_) => ok([membership()]);
    await open(tester);
    expect(find.text('Club A'), findsOneWidget);
    expect(textOf(tester, 'vip-facts-m1'), 'Member since Sun, Mar 1 · your host Marco');
    expect(textOf(tester, 'vip-ready-m1'), '2 ready to use');
    expect(find.text('Service · 0 of 2 left tonight'), findsOneWidget);
    expect(find.text('Used tonight'), findsOneWidget);
    expect(find.byKey(const Key('vip-code')), findsNothing, reason: 'the code appears only when asked for');
  });

  testWidgets('"Show at the door" shows the code in large letters', (tester) async {
    site.rpcs['vip_mine'] = (_) => ok([membership()]);
    await open(tester);
    await tester.tap(find.byKey(const Key('vip-show-m1')));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'vip-code'), 'AB12CD34');
    expect(find.text('Gold at Club A'), findsOneWidget);
  });

  testWidgets('a membership that has not started says when, and nothing is ready', (tester) async {
    site.rpcs['vip_mine'] = (_) => ok([membership(status: 'upcoming', extra: {'since': '2099-03-01', 'valid_until': '2099-09-01', 'host': null})]);
    await open(tester);
    expect(textOf(tester, 'vip-facts-m1'), startsWith('Starts '));
    expect(textOf(tester, 'vip-ready-m1'), '0 ready to use');
    expect(find.text('Not yet'), findsNWidgets(3));
  });

  testWidgets('not on any list: says how perks arrive', (tester) async {
    site.rpcs['vip_mine'] = (_) => ok(<Object>[]);
    await open(tester);
    expect(find.text('No VIP perks'), findsOneWidget);
  });

  testWidgets('a failure can be tried again', (tester) async {
    site.rpcs['vip_mine'] = (_) => raised('nope');
    await open(tester);
    expect(find.byKey(const Key('load-failed-message')), findsOneWidget);
    site.rpcs['vip_mine'] = (_) => ok([membership()]);
    await tester.tap(find.text('Try again'));
    await settleCalls(tester);
    expect(find.text('Club A'), findsOneWidget);
  });
  group('the Profile row', () {
    Future<void> openProfile(WidgetTester tester) async {
      final original = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exception is! NetworkImageLoadException) original?.call(details);
      };
      addTearDown(() => FlutterError.onError = original);
      await openSocial(tester, site, '/', features: const {}, fullPage: const MainNavigationScreen(), settle: false, overrides: [signedInAuth()]);
      await settleCalls(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await settleCalls(tester);
    }

    testWidgets('is there for someone on a venue\'s list, and opens the perks', (tester) async {
      site.rpcs['vip_mine'] = (_) => ok([membership()]);
      await openProfile(tester);
      final row = find.byKey(const Key('profile-vip'));
      await tester.ensureVisible(row);
      expect(find.descendant(of: row, matching: find.text('Gold at Club A')), findsOneWidget);
      await tester.tap(row);
      await settleCalls(tester);
      expect(find.byKey(const Key('vip-list')), findsOneWidget);
    });

    testWidgets('is not there for everyone else, nor before the website can answer', (tester) async {
      await openProfile(tester);
      expect(find.byKey(const Key('profile-my-bookings')), findsOneWidget);
      expect(find.byKey(const Key('profile-vip')), findsNothing);
    });
  });
}
