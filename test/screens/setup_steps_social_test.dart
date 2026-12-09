import 'dart:async';

import 'package:bottles_up_user/core/age/age_signal.dart';
import 'package:bottles_up_user/core/age/social_age.dart';
import 'package:bottles_up_user/features/onboarding/screens/setup_steps_screen.dart';
import 'package:bottles_up_user/features/onboarding/setup_social.dart';
import 'package:bottles_up_user/features/onboarding/setup_steps.dart';
import 'package:bottles_up_user/site/models/features.dart';
import 'package:bottles_up_user/site/models/inbox.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/adult.dart';
import '../support/fake_website.dart';
import '../support/pump_site.dart';

// The two social steps of the new-account walkthrough, interests and privacy. They belong to it only while the social side is open to the person (switched on by BottlesUp, and the
// phone has said they are 18 or over); with it closed the walkthrough is exactly photo, city, done. Every step can be skipped, Back goes back, and a save that fails says so
// without trapping anyone.

/// The age memory of a phone whose answer arrives when the test says so.
class _SlowMemory implements AgeMemory {
  final Completer<bool> answer = Completer<bool>();
  final List<bool> remembered = [];

  @override
  Future<bool> confirmed(String user) => answer.future;

  @override
  Future<void> remember(String user, bool oldEnough) async => remembered.add(oldEnough);
}

/// A phone that is asked again at the start, and answers when the test says so.
class _SlowSignal implements AgeSignal {
  final Completer<AgeAnswer> answer = Completer<AgeAnswer>();
  int asked = 0;

  @override
  Future<AgeAnswer> ask(int minimumAge) {
    asked++;
    return answer.future;
  }
}

void main() {
  late FakeWebsite site;
  late SetupSteps steps;

  /// What `profile_my_profiles` answers: the person's own profile once there is one.
  late List<Map<String, dynamic>> mine;
  late String messagesFrom;
  late bool onGuestLists;

  Map<String, dynamic> account({String? username = 'dana.lee', String? city = 'Toronto', String? bio, Map<String, dynamic> links = const {}}) =>
      {'id': 'u1', 'name': 'Dana Lee', 'city': city, 'avatar_url': null, 'username': username, 'bio': bio, 'social_links': links};

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    site = FakeWebsite();
    steps = SetupSteps();
    mine = [];
    messagesFrom = 'everyone';
    onGuestLists = false;
    site.tables['profiles'] = [account()];
    site.rpcs['profile_my_profiles'] = (_) => ok(mine);
    site.rpcs['save_my_profile'] = (_) => ok({'id': 'u1'});
    site.rpcs['profile_save_personal'] = (b) {
      mine = [profileRow(id: 'me', handle: 'dana.lee', privacy: b['p_privacy'] as String, interests: [for (final i in b['p_interests'] as List) i as String], mine: true)];
      return ok(mine.single);
    };
    site.rpcs['dm_privacy'] = (_) => ok({'who': messagesFrom});
    site.rpcs['dm_privacy_set'] = (b) {
      messagesFrom = b['p_who'] as String;
      return ok({'who': messagesFrom});
    };
    site.rpcs['guest_list_privacy'] = (_) => ok({'show': onGuestLists});
    site.rpcs['guest_list_privacy_set'] = (b) {
      onGuestLists = b['p_show'] as bool;
      return ok({'show': onGuestLists});
    };
    await site.signIn(createdAt: DateTime.now().toUtc().toIso8601String());
  });

  const on = {'social': true, 'inbox': true};

  /// Opens the walkthrough. [adult] is the phone having said 18 or over; with it false the real age check runs (and finds nothing remembered).
  Future<void> open(
    WidgetTester tester, {
    Map<String, bool> features = on,
    bool adult = true,
    List<Override> overrides = const [],
    ThemeData? theme,
    ThemeData? darkTheme,
    ThemeMode themeMode = ThemeMode.system,
    double textScale = 1,
  }) async {
    site.rpcs.putIfAbsent('site_features', () => (_) => ok(features));
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: setupStepsPath, routes: [
      GoRoute(path: setupStepsPath, builder: (_, __) => const SetupStepsScreen()),
      GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('home', key: Key('home')))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        siteClientProvider.overrideWithValue(site.client),
        setupStepsProvider.overrideWithValue(steps),
        if (adult) adultForSocial,
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: theme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
      ),
    ));
    await settleCalls(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;
  String title(WidgetTester tester) => textOf(tester, 'setup-title');
  String progress(WidgetTester tester) => textOf(tester, 'setup-progress');
  bool chipOn(WidgetTester tester, String word) => tester.widget<FilterChip>(find.byKey(Key('setup-interest-$word'))).selected;
  bool switchOn(WidgetTester tester, String key) => tester.widget<SwitchListTile>(find.byKey(Key(key))).value;
  MessagesFrom? chosenWho(WidgetTester tester) => tester.widget<RadioGroup<MessagesFrom>>(find.byType(RadioGroup<MessagesFrom>)).groupValue;
  List<Object?> bodies(String rpc) => [for (final r in site.forRpc(rpc)) r.body];

  /// Every call that would change something about the person's social profile.
  List<String> socialWrites() => [
        for (final r in site.rpcRequests)
          if (const {'save_my_profile', 'profile_save_personal', 'dm_privacy_set', 'guest_list_privacy_set'}.contains(r.name)) r.name,
      ];

  const interestsTitle = 'What are you into?';
  const privacyTitle = 'Who can see you?';
  const doneTitle = "You're all set";

  /// From the photo step to the interests step with a city already saved.
  Future<void> toInterests(WidgetTester tester) async {
    await tap(tester, 'setup-next');
    await tap(tester, 'setup-next');
    expect(title(tester), interestsTitle);
  }

  Future<void> toPrivacy(WidgetTester tester) async {
    await toInterests(tester);
    await tap(tester, 'setup-skip');
    expect(title(tester), privacyTitle);
  }

  group('with the social side closed the walkthrough is the one it always was', () {
    testWidgets('switched off: photo, city, done, and nothing about social is asked for', (tester) async {
      await open(tester, features: const {'social': false, 'inbox': true});
      expect(progress(tester), '1 of 3');
      await tap(tester, 'setup-next');
      expect(progress(tester), '2 of 3');
      expect(title(tester), 'Where do you go out?');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(site.forRpc('profile_my_profiles'), isEmpty);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('switched on, but the phone has not said they are 18 or over: still photo, city, done', (tester) async {
      await open(tester, adult: false);
      expect(progress(tester), '1 of 3');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(site.forRpc('profile_my_profiles'), isEmpty);
    });

    testWidgets('the switches cannot be read: photo, city, done', (tester) async {
      site.rpcs['site_features'] = (_) => raised('nope');
      await open(tester);
      expect(progress(tester), '1 of 3');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
    });
  });

  group('with the social side open', () {
    testWidgets('five steps: interests and privacy come between the city and the end, and Back goes back through them', (tester) async {
      await open(tester);
      expect(progress(tester), '1 of 5');
      await tap(tester, 'setup-next');
      expect(progress(tester), '2 of 5');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(progress(tester), '3 of 5');
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      expect(progress(tester), '4 of 5');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '5 of 5');
      expect(find.byKey(const Key('setup-skip')), findsNothing);

      await tap(tester, 'setup-back');
      expect(title(tester), privacyTitle);
      await tap(tester, 'setup-back');
      expect(title(tester), interestsTitle);
      await tap(tester, 'setup-back');
      expect(title(tester), 'Where do you go out?');
      expect(socialWrites(), isEmpty, reason: 'Continue with nothing chosen saves nothing');
    });

    testWidgets('every step can be skipped, and nothing is saved by skipping', (tester) async {
      await open(tester);
      for (var i = 0; i < 4; i++) {
        await tap(tester, 'setup-skip');
      }
      expect(title(tester), doneTitle);
      expect(progress(tester), '5 of 5');
      expect(socialWrites(), isEmpty);
    });

    testWidgets('the phone\'s own back button goes back through the new steps too', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump();
      expect(title(tester), interestsTitle);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump();
      expect(title(tester), 'Where do you go out?');
    });

    testWidgets('finishing still goes home and marks the account', (tester) async {
      await open(tester);
      for (var i = 0; i < 4; i++) {
        await tap(tester, 'setup-skip');
      }
      await tap(tester, 'setup-finish');
      expect(find.byKey(const Key('home')), findsOneWidget);
      expect(site.accountUpdates.single['data'], {setupDoneKey: true});
    });
  });

  group('the interests', () {
    testWidgets('are chosen by tapping, or typed; saving finishes the account\'s details first and then saves the profile', (tester) async {
      await open(tester);
      await toInterests(tester);
      expect(find.text('Afrobeats'), findsOneWidget);
      expect(chipOn(tester, 'afrobeats'), isFalse);
      await tap(tester, 'setup-interest-afrobeats');
      await tap(tester, 'setup-interest-rooftops');
      expect(chipOn(tester, 'afrobeats'), isTrue);
      await tap(tester, 'setup-interest-hip hop');
      await tap(tester, 'setup-interest-hip hop');
      expect(chipOn(tester, 'hip hop'), isFalse, reason: 'a second tap takes it off again');
      await tester.enterText(find.byKey(const Key('setup-interest-field')), '  Jazz   Night ');
      await tap(tester, 'setup-interest-add');
      expect(chipOn(tester, 'jazz night'), isTrue);
      expect(tester.widget<TextField>(find.byKey(const Key('setup-interest-field'))).controller!.text, isEmpty);

      await tap(tester, 'setup-next');
      expect(bodies('save_my_profile').single, {'p_name': 'Dana Lee', 'p_username': 'dana.lee', 'p_city': 'Toronto', 'p_bio': null, 'p_social': <String, dynamic>{}});
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'public',
        'p_interests': ['afrobeats', 'rooftops', 'jazz night']
      });
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(title(tester), privacyTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('the bio and links the account already has are sent back as they were, never wiped', (tester) async {
      site.tables['profiles'] = [
        account(bio: 'Nights out, done right.', links: {'instagram': 'dana.lee', 'website': 'https://dana.example'})
      ];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(bodies('save_my_profile').single, {
        'p_name': 'Dana Lee',
        'p_username': 'dana.lee',
        'p_city': 'Toronto',
        'p_bio': 'Nights out, done right.',
        'p_social': {'instagram': 'dana.lee', 'website': 'https://dana.example'},
      });
    });

    testWidgets('after a save the rest of the app reads the person\'s profile again', (tester) async {
      await open(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(SetupStepsScreen)));
      expect(await tester.runAsync(() => container.read(myProfilesProvider.future)), isEmpty);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      final after = await tester.runAsync(() => container.read(myProfilesProvider.future));
      expect(after!.single.interests, ['house']);
    });

    testWidgets('with nothing chosen, Continue saves nothing and goes on', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('no more than ten, and the person is told', (tester) async {
      await open(tester);
      await toInterests(tester);
      final first = setupInterestChoices.take(10).map((c) => c.value).toList();
      for (final w in first) {
        await tap(tester, 'setup-interest-$w');
      }
      await tap(tester, 'setup-interest-${setupInterestChoices[10].value}');
      expect(textOf(tester, 'setup-step-problem'), 'Choose up to 10 interests.');
      expect(chipOn(tester, setupInterestChoices[10].value), isFalse);
      await tap(tester, 'setup-interest-${first.first}');
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      await tester.enterText(find.byKey(const Key('setup-interest-field')), 'x');
      await tap(tester, 'setup-interest-add');
      expect(textOf(tester, 'setup-step-problem'), 'An interest must be 2 to 30 characters.');
    });

    testWidgets('what the person chose before is shown as chosen, and saving the same words sends nothing', (tester) async {
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, interests: ['afrobeats', 'vinyl nights'])];
      await open(tester);
      await toInterests(tester);
      expect(chipOn(tester, 'afrobeats'), isTrue);
      expect(chipOn(tester, 'vinyl nights'), isTrue);
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('an existing profile is only updated: its own privacy is kept and its details are not sent again', (tester) async {
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: 'private', interests: ['afrobeats'])];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-techno');
      await tap(tester, 'setup-next');
      expect(site.forRpc('save_my_profile'), isEmpty);
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'private',
        'p_interests': ['afrobeats', 'techno']
      });
    });

    testWidgets('when it cannot be saved the person is told in plain words, stays, and can try again or skip', (tester) async {
      var fail = true;
      site.rpcs['profile_save_personal'] = (b) => fail ? (status: 500, body: {'message': 'boom'}) : ok(profileRow(id: 'me', handle: 'dana.lee', mine: true, interests: [for (final i in b['p_interests'] as List) i as String]));
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your profile. Check your connection and try again.');
      expect(title(tester), interestsTitle);
      expect(chipOn(tester, 'house'), isTrue, reason: 'what was chosen is still chosen');
      expect(tester.widget<FilledButton>(find.byKey(const Key('setup-next'))).onPressed, isNotNull);

      fail = false;
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('a refusal from the website is shown in its own words, and Skip still works', (tester) async {
      site.rpcs['save_my_profile'] = (_) => raised('username is not available');
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'Username is not available.');
      expect(site.forRpc('profile_save_personal'), isEmpty, reason: 'the profile is not made on top of details that were refused');
      await tap(tester, 'setup-skip');
      expect(title(tester), privacyTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('an account with no username is told what to do, and nothing is sent', (tester) async {
      site.tables['profiles'] = [account(username: null)];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsUsername);
      expect(socialWrites(), isEmpty);
      expect(title(tester), interestsTitle);
    });

    testWidgets('an account with no city is told to go back and add one', (tester) async {
      site.tables['profiles'] = [account(city: null)];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsNameAndCity);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('the account\'s details cannot be read: a plain message, nothing sent', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      site.tableErrors['GET profiles'] = (status: 500, body: {'message': 'failed'});
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not load your details. Check your connection and try again.');
      expect(socialWrites(), isEmpty);
    });

    testWidgets('what the person already has cannot be read: nothing is guessed, there is a way to try again, and Skip works', (tester) async {
      var fail = true;
      site.rpcs['profile_my_profiles'] = (_) => fail ? (status: 500, body: {'message': 'boom'}) : ok(mine);
      await open(tester);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(textOf(tester, 'setup-step-problem'), 'We could not load your profiles. Check your connection and try again.');
      expect(find.byKey(const Key('setup-interest-afrobeats')), findsNothing);
      expect(find.byKey(const Key('setup-next')), findsNothing);

      fail = false;
      await tap(tester, 'setup-social-retry');
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(find.byKey(const Key('setup-interest-afrobeats')), findsOneWidget);
    });

    testWidgets('the same read failing on the privacy step can be skipped', (tester) async {
      site.rpcs['profile_my_profiles'] = (_) => (status: 500, body: {'message': 'boom'});
      await open(tester);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-skip');
      expect(title(tester), privacyTitle);
      expect(find.byKey(const Key('setup-social-retry')), findsOneWidget);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(socialWrites(), isEmpty);
    });
  });

  group('the privacy step', () {
    testWidgets('offers the three settings Privacy settings has, each at the website\'s default', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      expect(switchOn(tester, 'setup-private'), isFalse);
      expect(switchOn(tester, 'setup-guest-lists'), isFalse);
      expect(chosenWho(tester), MessagesFrom.everyone);
      expect(find.text('Private account'), findsOneWidget);
      expect(find.text('Show me on guest lists'), findsOneWidget);
      expect(find.text('Who can message me'), findsOneWidget);
      for (final c in MessagesFrom.values) {
        expect(find.byKey(Key('setup-messages-from-${c.name}')), findsOneWidget);
      }
    });

    testWidgets('Continue with nothing changed saves nothing', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('for someone with no profile yet, a change makes the profile first and then applies each setting to it', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-guest-lists');
      await tap(tester, 'setup-messages-from-nobody');
      expect(chosenWho(tester), MessagesFrom.nobody);
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'dm_privacy_set', 'guest_list_privacy_set']);
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
      expect(bodies('dm_privacy_set').single, {'p_actor': 'me', 'p_who': 'nobody'});
      expect(bodies('guest_list_privacy_set').single, {'p_actor': 'me', 'p_show': true});
      expect(title(tester), doneTitle);
    });

    testWidgets('after interests were saved, the privacy choice keeps them and does not send the details again', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-afrobeats');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'profile_save_personal']);
      expect(bodies('profile_save_personal').last, {
        'p_privacy': 'private',
        'p_interests': ['afrobeats']
      });
      expect(site.forRpc('dm_privacy_set'), isEmpty);
    });

    testWidgets('interests that were chosen but skipped past are not saved by the privacy step', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-afrobeats');
      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
    });

    testWidgets('a person who already has settings sees them, and only what they change is sent', (tester) async {
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: 'private', interests: ['afrobeats'])];
      messagesFrom = 'following';
      onGuestLists = true;
      await open(tester);
      await toPrivacy(tester);
      expect(switchOn(tester, 'setup-private'), isTrue);
      expect(switchOn(tester, 'setup-guest-lists'), isTrue);
      expect(chosenWho(tester), MessagesFrom.following);
      expect(bodies('dm_privacy').single, {'p_actor': 'me'});

      await tap(tester, 'setup-guest-lists');
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['guest_list_privacy_set']);
      expect(bodies('guest_list_privacy_set').single, {'p_actor': 'me', 'p_show': false});
    });

    testWidgets('"who can message me" is left out, and never asked for, while messages are switched off', (tester) async {
      await open(tester, features: const {'social': true});
      await toPrivacy(tester);
      expect(find.text('Who can message me'), findsNothing);
      expect(find.byType(RadioGroup<MessagesFrom>), findsNothing);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(site.forRpc('dm_privacy'), isEmpty);
    });

    testWidgets('a failure part way is told plainly, and trying again sends only what is left', (tester) async {
      var failMessages = true;
      site.rpcs['dm_privacy_set'] = (b) => failMessages ? raised('Choose who can message you.') : ok({'who': b['p_who']});
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-guest-lists');
      await tap(tester, 'setup-messages-from-following');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'Choose who can message you.');
      expect(title(tester), privacyTitle);
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'dm_privacy_set']);
      expect(switchOn(tester, 'setup-private'), isTrue);

      failMessages = false;
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'dm_privacy_set', 'dm_privacy_set', 'guest_list_privacy_set']);
      expect(title(tester), doneTitle);
    });

    testWidgets('a failure on the last part: trying again does not send the parts that already got through', (tester) async {
      var failGuests = true;
      site.rpcs['guest_list_privacy_set'] = (b) => failGuests ? (status: 500, body: {'message': 'boom'}) : ok({'show': b['p_show']});
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-guest-lists');
      await tap(tester, 'setup-messages-from-nobody');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'That did not go through. Check your connection and try again.');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'dm_privacy_set', 'guest_list_privacy_set']);

      failGuests = false;
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal', 'dm_privacy_set', 'guest_list_privacy_set', 'guest_list_privacy_set']);
      expect(title(tester), doneTitle);
    });

    testWidgets('a failed save says so in plain words and Skip still goes on', (tester) async {
      site.rpcs['save_my_profile'] = (_) => (status: 500, body: {'message': 'boom'});
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your details. Check your connection and try again.');
      expect(title(tester), privacyTitle);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('the Back button is not left in a spinner by a failed save', (tester) async {
      site.rpcs['profile_save_personal'] = (_) => (status: 500, body: {'message': 'boom'});
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(find.text('Saving...'), findsNothing);
      await tap(tester, 'setup-back');
      expect(title(tester), interestsTitle);
    });
  });

  group('while it is still being found out whether the social side is open', () {
    testWidgets('no count is shown, Continue on the city waits a moment, and the steps appear once the age answer is back', (tester) async {
      final memory = _SlowMemory();
      final signal = _SlowSignal();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(signal)]);
      expect(progress(tester), 'Step 1');
      await tap(tester, 'setup-next');
      expect(progress(tester), 'Step 2');
      await tap(tester, 'setup-next');
      expect(title(tester), 'Where do you go out?', reason: 'it does not guess');
      expect(find.text('One moment...'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('setup-next'))).onPressed, isNull);
      expect(tester.widget<TextButton>(find.byKey(const Key('setup-skip'))).onPressed, isNull);

      memory.answer.complete(true);
      await tester.pump();
      await tester.pump();
      expect(title(tester), interestsTitle);
      expect(progress(tester), '3 of 5');
      signal.answer.complete(AgeAnswer.adult);
      await tester.pump();
      expect(title(tester), interestsTitle, reason: 'the phone agreeing again changes nothing');
    });

    testWidgets('when the age answer is no, the walkthrough goes straight to the end, and no step was ever shown', (tester) async {
      final memory = _SlowMemory();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(_SlowSignal())]);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      memory.answer.complete(false);
      await tester.pump();
      await tester.pump();
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(site.forRpc('profile_my_profiles'), isEmpty);
    });

    testWidgets('someone who is early on a step before it is known sees the steps arrive in the count, never leave it', (tester) async {
      final memory = _SlowMemory();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(_SlowSignal())]);
      expect(progress(tester), 'Step 1');
      memory.answer.complete(true);
      await tester.pump();
      await tester.pump();
      expect(progress(tester), '1 of 5');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle, reason: 'no waiting when it was already known');
    });

    testWidgets('while the switches themselves are still being read, the same', (tester) async {
      final switches = Completer<SiteFeatures>();
      await open(tester, overrides: [featuresProvider.overrideWith((ref) => switches.future)]);
      expect(progress(tester), 'Step 1');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      switches.complete(const SiteFeatures({'social', 'inbox'}));
      await tester.pump();
      await tester.pump();
      expect(title(tester), interestsTitle);
      expect(progress(tester), '3 of 5');
    });

    testWidgets('Back leaves the waiting, and the answer arriving later does not move the person', (tester) async {
      final memory = _SlowMemory();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(_SlowSignal())]);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      await tap(tester, 'setup-back');
      expect(title(tester), 'Add a photo');
      memory.answer.complete(true);
      await tester.pump();
      await tester.pump();
      expect(title(tester), 'Add a photo');
      expect(progress(tester), '1 of 5');
    });

    testWidgets('if the answer never comes the walkthrough goes on without the social steps, and a late answer does not add them', (tester) async {
      final memory = _SlowMemory();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(_SlowSignal())]);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(title(tester), 'Where do you go out?');
      await tester.pump(const Duration(seconds: 4));
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      memory.answer.complete(true);
      await tester.pump();
      await tester.pump();
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
    });

    testWidgets('if the phone then says the person is under 18, the rest of the social steps are dropped and nothing more is saved', (tester) async {
      final memory = _SlowMemory()..answer.complete(true);
      final signal = _SlowSignal();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(signal)]);
      expect(progress(tester), '1 of 5');
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      signal.answer.complete(AgeAnswer.underage);
      await tester.pump();
      await tester.pump();
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(socialWrites(), isEmpty);
      expect(memory.remembered, [false]);
      await tap(tester, 'setup-back');
      expect(title(tester), 'Where do you go out?');
    });
  });

  group('the look', () {
    for (final (name, mode) in [('light', ThemeMode.light), ('dark', ThemeMode.dark)]) {
      testWidgets('both new steps are laid out in the $name look, with large text, and the chosen chips can be told from the others', (tester) async {
        await open(tester, theme: AppTheme.lightTheme, darkTheme: AppTheme.darkTheme, themeMode: mode, textScale: 1.6);
        await toInterests(tester);
        await tap(tester, 'setup-interest-afrobeats');
        expect(tester.takeException(), isNull);
        final chosen = tester.widget<FilterChip>(find.byKey(const Key('setup-interest-afrobeats')));
        final other = tester.widget<FilterChip>(find.byKey(const Key('setup-interest-house')));
        expect(chosen.selected, isTrue);
        expect(other.selected, isFalse);
        final bg = ThemeData.estimateBrightnessForColor(Theme.of(tester.element(find.byKey(const Key('setup-title')))).scaffoldBackgroundColor);
        expect(bg, mode == ThemeMode.light ? Brightness.light : Brightness.dark);
        await tap(tester, 'setup-skip');
        expect(title(tester), privacyTitle);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('setup-messages-from-nobody')));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('whether the steps are shown', () {
    ProviderContainer make(Future<SiteFeatures> features, {SocialAgeState? age}) {
      final c = ProviderContainer(overrides: [
        featuresProvider.overrideWith((ref) => features),
        socialAgeProvider.overrideWith((ref) {
          if (age == null) throw StateError('the age check must not be started from here');
          return _Preset(age);
        }),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    Future<bool?> plan(Future<SiteFeatures> features, {SocialAgeState? age, bool wait = true}) async {
      final c = make(features, age: age);
      if (wait) {
        try {
          await c.read(featuresProvider.future);
        } catch (_) {
          // an error is one of the answers
        }
      }
      return c.read(setupWithSocialProvider);
    }

    const switchedOn = SiteFeatures({Feature.social});

    test('unknown while the switches are being read', () async {
      expect(await plan(Completer<SiteFeatures>().future, wait: false), isNull);
    });

    test('no while social is off, or the switches could not be read, and the age check is never started', () async {
      expect(await plan(Future.value(const SiteFeatures.allOff())), isFalse);
      expect(await plan(Future<SiteFeatures>.error(StateError('down'))), isFalse);
    });

    test('unknown while the remembered age answer is read, or the phone is being asked', () async {
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(restoring: true)), isNull);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(asking: true)), isNull);
    });

    test('yes once the phone has said 18 or over, no when it has not', () async {
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(confirmed: true)), isTrue);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState()), isFalse);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(answer: AgeAnswer.underage)), isFalse);
    });
  });
}

/// An age check that starts in the state it is given.
class _Preset extends SocialAge {
  _Preset(SocialAgeState first) : super(const AgeSignal(), const AgeMemory(), null) {
    state = first;
  }
}
