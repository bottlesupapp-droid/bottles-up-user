import 'dart:convert';
import 'dart:io';

import 'package:bottles_up_user/features/profile/screens/edit_profile_screen.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/website_files.dart';

// Account details: what Edit profile writes into `profiles` must be what "Finish your profile" and "Set up your profile" accept, so saving here never sends the person back to
// either one, and never blanks something they already gave.
void main() {
  late FakeWebsite site;

  void profile({String? email = 'dana@example.com', String name = 'Dana Lee', String? phone = '+14165550100'}) {
    site.tables['profiles'] = [
      {'id': 'u1', 'name': name, 'email': email, 'phone_number': phone, 'date_of_birth': '1995-03-04', 'avatar_url': null, 'city': 'Ottawa'}
    ];
  }

  setUp(() async {
    site = FakeWebsite();
    profile();
    await site.signIn(metadata: {'name': 'Dana Lee'});
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/edit'), child: const Text('open')))),
      GoRoute(path: '/edit', builder: (_, __) => const EditProfileScreen()),
    ]);
    await tester.pumpWidget(ProviderScope(overrides: [siteClientProvider.overrideWithValue(site.client)], child: MaterialApp.router(routerConfig: router)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await settleCalls(tester);
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pump();
    await settleCalls(tester);
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// What was sent to `profiles` to save: the update, or, when the person had no row yet, the insert that follows it.
  List<TableRequest> writes() => site.forTable('profiles').where((r) => r.method == 'PATCH' || r.method == 'POST').toList();

  Map<String, dynamic> written() => Map<String, dynamic>.from(writes().last.body! as Map);

  bool wasSaved() => writes().isNotEmpty;

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  group('the e-mail on the profile', () {
    testWidgets('a phone sign-up has no e-mail on the sign-in: saving leaves the e-mail on the profile alone', (tester) async {
      // Finish your profile asked this person for an e-mail and saved it on the profile. The sign-in has none, so sending it would blank the profile's.
      await site.signIn(email: null, metadata: {'name': 'Dana Lee'});
      await open(tester);
      await save(tester);
      expect(wasSaved(), isTrue, reason: 'the save went through');
      expect(written().containsKey('email'), isFalse);
      expect(written(), containsPair('phone_number', '+14165550100'));
      expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
    });

    testWidgets('a person who has a profile gets it UPDATED, never inserted: the database refuses an insert with no e-mail, even for a row that exists', (tester) async {
      await open(tester);
      await save(tester);
      expect(site.forTable('profiles').where((r) => r.method == 'PATCH'), hasLength(1));
      expect(site.forTable('profiles').where((r) => r.method == 'POST'), isEmpty);
      expect(site.forTable('profiles').singleWhere((r) => r.method == 'PATCH').query['id'], 'eq.u1');
      expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
      expect(find.text('We could not save your profile. Check your connection and try again.'), findsNothing);
    });

    testWidgets('an e-mail the profile already has is never replaced by the sign-in\'s', (tester) async {
      await site.signIn(email: 'other@example.com', metadata: {'name': 'Dana Lee'});
      await open(tester);
      await save(tester);
      expect(written().containsKey('email'), isFalse);
    });

    testWidgets('a profile with no e-mail is given the sign-in\'s', (tester) async {
      profile(email: '');
      await open(tester);
      await save(tester);
      expect(written()['email'], 'dana@example.com');
    });

    testWidgets('a person with no profile row yet gets one, with the sign-in\'s e-mail', (tester) async {
      site.tables['profiles'] = [];
      await open(tester);
      await type(tester, 'edit-phone', '+1 416 555 0100');
      await tester.tap(find.byKey(const Key('dob-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2000'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(wasSaved(), isTrue);
      expect(written(), containsPair('email', 'dana@example.com'));
      expect(written(), containsPair('id', 'u1'));
      expect(site.forTable('profiles').where((r) => r.method == 'PATCH'), hasLength(1), reason: 'the row is looked for first');
      expect(site.forTable('profiles').where((r) => r.method == 'POST'), hasLength(1), reason: 'and made only when there is none');
      expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
    });

    testWidgets('when the saved profile cannot be read, the e-mail is left alone too: it may already have one', (tester) async {
      site.tableErrors['GET profiles'] = (status: 500, body: {'message': 'failed'});
      await open(tester);
      await tester.tap(find.byKey(const Key('dob-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2000'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(wasSaved(), isTrue);
      expect(written().containsKey('email'), isFalse);
    });

    testWidgets('the e-mail box shows the profile\'s e-mail when the sign-in has none', (tester) async {
      await site.signIn(email: null, metadata: {'name': 'Dana Lee'});
      await open(tester);
      expect(find.text('dana@example.com'), findsOneWidget);
    });

    for (final address in ['dana+club@example.com', 'dana@example.photography']) {
      testWidgets('a locked e-mail box never stops a save: $address is as good as any other', (tester) async {
        profile(email: address);
        await site.signIn(email: address, metadata: {'name': 'Dana Lee'});
        await open(tester);
        await save(tester);
        expect(wasSaved(), isTrue);
        expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
        expect(find.textContaining('valid email'), findsNothing);
      });
    }
  });

  group('the phone number', () {
    testWidgets('is needed: "Finish your profile" would ask for it again if it were cleared', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', '');
      await save(tester);
      expect(find.text('Enter your phone number'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });

    testWidgets('a number with more than 15 digits is refused, as it is at "Finish your profile"', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', '1234567890123456');
      await save(tester);
      expect(find.text('That phone number is too long'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });

    testWidgets('a number made of spaces and dashes is refused', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', '---- ---- ----');
      await save(tester);
      expect(find.text('Enter your phone number'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });

    testWidgets('letters are refused, and so is a number that is too short', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', 'call 4165550100');
      await save(tester);
      expect(find.text('Please enter a valid phone number'), findsOneWidget);
      expect(wasSaved(), isFalse);
      await type(tester, 'edit-phone', '555-01');
      await save(tester);
      expect(find.text('That phone number is too short'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });

    testWidgets('a number "Finish your profile" accepts is accepted here too: 7 to 15 digits, with spaces, dashes and brackets', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', '555 0100');
      await save(tester);
      expect(written()['phone_number'], '555 0100');
      expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
    });

    testWidgets('a good number is saved as typed, without the spaces around it', (tester) async {
      await open(tester);
      await type(tester, 'edit-phone', '  +1 (416) 555-0100 ');
      await save(tester);
      expect(written()['phone_number'], '+1 (416) 555-0100');
    });

    testWidgets('the label no longer says optional, and the note under the form says what is needed', (tester) async {
      await open(tester);
      expect(find.text('Phone Number (Optional)'), findsNothing);
      expect(find.text('Phone number'), findsOneWidget);
      expect(find.textContaining('All information is optional'), findsNothing);
      expect(find.textContaining('Your name, phone number and date of birth are needed'), findsOneWidget);
    });
  });

  group('the name', () {
    testWidgets('can be 100 characters, as the website\'s "Set up your profile" allows', (tester) async {
      profile(name: 'N' * 100);
      await open(tester);
      await save(tester);
      expect(written()['name'], 'N' * 100);
    });

    testWidgets('a name of 101 characters is refused with a sentence, not saved to make "Set up your profile" fail later', (tester) async {
      await open(tester);
      await type(tester, 'edit-name', 'N' * 101);
      await save(tester);
      expect(find.text('Your name can be 100 characters at most.'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });

    testWidgets('an empty name is still refused', (tester) async {
      await open(tester);
      await type(tester, 'edit-name', '   ');
      await save(tester);
      expect(find.text('Please enter your name'), findsOneWidget);
      expect(wasSaved(), isFalse);
    });
  });

  group('against what production holds (docs/production_snapshot, read 24 Oct 2026)', () {
    final snap = jsonDecode(File('docs/production_snapshot/production_snapshot.json').readAsStringSync()) as Map<String, dynamic>;
    final columns = {for (final c in (snap['columns'] as Map<String, dynamic>)['profiles'] as List) (c as Map)['name'] as String: Map<String, dynamic>.from(c)};
    final policies = [for (final p in snap['policies'] as List) if ((p as Map)['table'] == 'profiles') Map<String, dynamic>.from(p)];

    testWidgets('every column Edit profile reads and writes is in production', (tester) async {
      await open(tester);
      await save(tester);
      final read = site.forTable('profiles').firstWhere((r) => r.method == 'GET').query['select']!.split(',').map((c) => c.trim());
      // date_of_birth was added after the snapshot was read: the website's migration 20261112100000, applied to production on 4 Nov (audit 27: all 8 rows ok).
      for (final c in [...read, ...written().keys].where((c) => c != 'date_of_birth')) {
        expect(columns, contains(c), reason: 'profiles.$c is used by Edit profile but is not in production');
      }
      expect(written(), contains('date_of_birth'));
    });

    test('date_of_birth, which came after the snapshot, is in the website\'s migrations', () {
      expect(columnsOf('profiles'), contains('date_of_birth'));
    }, skip: websiteIsHere ? null : websiteMissing);

    testWidgets('what Edit profile writes is never a column the person must not choose: an admin flag, a rank, the username or the sign-up date', (tester) async {
      await open(tester);
      await save(tester);
      expect(written().keys, isNot(anyOf(contains('is_admin'), contains('role'), contains('verified'), contains('username'), contains('created_at'), contains('profile_completed_at'))));
    });

    test('the e-mail on a profile is required in production, which is why a missing one must never be written as an empty text', () {
      expect(columns['email']!['nullable'], isFalse);
      expect(columns['phone_number']!['nullable'], isTrue);
    });

    test('a person can read, make and change only their own row, and nobody deletes one from the app', () {
      Map<String, dynamic> one(String cmd) => policies.firstWhere((p) => p['cmd'] == cmd && !(p['name'] as String).contains('admin'));
      expect(one('SELECT')['using'], '(auth.uid() = id)');
      expect(one('UPDATE')['using'], '(auth.uid() = id)');
      expect(one('INSERT')['check'], '(auth.uid() = id)');
      expect(policies.where((p) => p['cmd'] == 'DELETE'), isEmpty);
    });
  });
}
