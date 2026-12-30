import 'dart:async';
import 'dart:io';

import 'package:bottles_up_user/core/age/age_signal.dart';
import 'package:bottles_up_user/core/age/social_age.dart';
import 'package:bottles_up_user/features/onboarding/screens/setup_steps_screen.dart';
import 'package:bottles_up_user/features/profile/logic/data_collected.dart';
import 'package:bottles_up_user/features/onboarding/setup_social.dart';
import 'package:bottles_up_user/features/onboarding/setup_steps.dart';
import 'package:bottles_up_user/features/social/widgets/age_check.dart';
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

/// A social helper whose first read of what the person has waits until the test lets it through.
class _SlowStart extends SetupSocial {
  _SlowStart({required super.db, required super.profiles, required super.inbox, required super.people});

  final Completer<SocialStart> start = Completer<SocialStart>();

  @override
  Future<SocialStart> load({required bool messages}) => start.future;
}

/// A phone that answers each time it is asked, with the next of [answers] (the last one again after that).
class _Phone implements AgeSignal {
  _Phone([this.answers = const [AgeAnswer.adult]]);

  final List<AgeAnswer> answers;
  int asked = 0;

  @override
  Future<AgeAnswer> ask(int minimumAge) async {
    final answer = answers[asked < answers.length ? asked : answers.length - 1];
    asked++;
    return answer;
  }
}

void main() {
  late FakeWebsite site;
  late SetupSteps steps;

  /// What `profile_my_profiles` answers: the person's own profile once there is one.
  late List<Map<String, dynamic>> mine;
  late String messagesFrom;
  late bool onGuestLists;

  Map<String, dynamic> account({String? username = 'dana.lee', String? city = 'Toronto', String? name = 'Dana Lee', String? bio, Map<String, dynamic> links = const {}}) =>
      {'id': 'u1', 'name': name, 'city': city, 'avatar_url': null, 'username': username, 'bio': bio, 'social_links': links};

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
    site.rpcs['handle_available'] = (_) => ok(true);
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

  /// A new account on a phone that has not been asked: social is on, nothing is remembered, and [phone] answers when the person taps the check.
  Future<_SlowMemory> openNew(WidgetTester tester, _Phone phone, {Map<String, bool> features = on}) async {
    final memory = _SlowMemory()..answer.complete(false);
    await open(tester, features: features, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(phone)]);
    return memory;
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

  const ageTitle = 'Want to use social?';
  const usernameTitle = 'Choose a username';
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
    testWidgets('switched off: photo, city, done, and nothing about social is asked for, not even the phone\'s age', (tester) async {
      final phone = _Phone();
      await open(tester, features: const {'social': false, 'inbox': true}, adult: false, overrides: [ageSignalProvider.overrideWithValue(phone)]);
      expect(progress(tester), '1 of 3');
      await tap(tester, 'setup-next');
      expect(progress(tester), '2 of 3');
      expect(title(tester), 'Where do you go out?');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(find.byKey(const Key('age-card')), findsNothing);
      expect(phone.asked, 0);
      expect(site.forRpc('profile_my_profiles'), isEmpty);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('the switches cannot be read: photo, city, done, and no age question', (tester) async {
      site.rpcs['site_features'] = (_) => raised('nope');
      final phone = _Phone();
      await open(tester, adult: false, overrides: [ageSignalProvider.overrideWithValue(phone)]);
      expect(progress(tester), '1 of 3');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(phone.asked, 0);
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
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal'], reason: 'Continue on the privacy step made the profile, private as offered');
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
    });

    testWidgets('every step can be skipped; skipping the privacy step makes a private profile and saves nothing else', (tester) async {
      await open(tester);
      for (var i = 0; i < 4; i++) {
        await tap(tester, 'setup-skip');
      }
      expect(title(tester), doneTitle);
      expect(progress(tester), '5 of 5');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal'], reason: 'skipping the privacy step makes the profile, private, with nothing chosen');
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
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
    testWidgets('are chosen by tapping, or typed; they wait for the privacy step, which finishes the account\'s details and then saves the profile', (tester) async {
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
      // With no social profile yet, nothing is made here: it would be public (the website's default) before the person has seen who can see them.
      expect(socialWrites(), isEmpty);
      expect(title(tester), privacyTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);

      // The privacy step then makes the profile: the account's details first, then the profile with the interests that waited, at the privacy chosen there (here, left as it is: private).
      await tap(tester, 'setup-next');
      expect(bodies('save_my_profile').single, {'p_name': 'Dana Lee', 'p_username': 'dana.lee', 'p_city': 'Toronto', 'p_bio': null, 'p_social': <String, dynamic>{}});
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'private',
        'p_interests': ['afrobeats', 'rooftops', 'jazz night']
      });
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(title(tester), doneTitle);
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

    testWidgets('on an existing profile, when it cannot be saved the person is told in plain words, stays, and can try again or skip', (tester) async {
      var fail = true;
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, interests: ['afrobeats'])];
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

    testWidgets('with no profile yet, a failure on the privacy step is told in plain words, the interests are still waiting, and trying again saves them', (tester) async {
      var fail = true;
      site.rpcs['profile_save_personal'] = (b) => fail
          ? (status: 500, body: {'message': 'boom'})
          : ok(profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: b['p_privacy'] as String, interests: [for (final i in b['p_interests'] as List) i as String]));
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your profile. Check your connection and try again.');
      expect(title(tester), privacyTitle);

      fail = false;
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(bodies('profile_save_personal').last, {
        'p_privacy': 'private',
        'p_interests': ['house']
      });
    });

    testWidgets('a refusal from the website is shown in its own words, and Skip still works', (tester) async {
      site.rpcs['save_my_profile'] = (_) => raised('username is not available');
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle, reason: 'nothing is sent from the interests step, so nothing is refused there');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'Username is not available.');
      expect(site.forRpc('profile_save_personal'), isEmpty, reason: 'the profile is not made on top of details that were refused');
      expect(title(tester), privacyTitle);

      // Skip tries once more for the interests that were chosen; refused again, it says they were left out, and the next Skip goes on.
      await tap(tester, 'setup-skip');
      expect(textOf(tester, 'setup-step-problem'), 'Username is not available. Your interests were left out for now.');
      expect(title(tester), privacyTitle);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(site.forRpc('profile_save_personal'), isEmpty);
    });

    testWidgets('a username that has gone missing since the steps began is told plainly, and nothing is sent', (tester) async {
      await open(tester);
      await toInterests(tester);
      site.tables['profiles'] = [account(username: null)];
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsUsername);
      expect(socialWrites(), isEmpty);
      expect(title(tester), privacyTitle);
    });

    testWidgets('an account with no city is told to go back and add one, and the message does not mention the name', (tester) async {
      site.tables['profiles'] = [account(city: null)];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsCity);
      expect(setupNeedsCity, isNot(contains('name')));
      expect(socialWrites(), isEmpty);
    });

    testWidgets('an account with no name (a phone-number account never gave one) is told the name is missing, not the city', (tester) async {
      site.tables['profiles'] = [account(name: null)];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsName);
      expect(setupNeedsName, contains('name'));
      expect(setupNeedsName, isNot(contains('city')));
      expect(socialWrites(), isEmpty);
    });

    testWidgets('an account with neither name nor city is told both are missing', (tester) async {
      site.tables['profiles'] = [account(name: null, city: null)];
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsNameAndCity);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('the account\'s details cannot be read: a plain message, nothing sent', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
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
    testWidgets('offers the three settings Privacy settings has: a new profile starts private, the other two are at the website\'s default', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      expect(switchOn(tester, 'setup-private'), isTrue, reason: 'a new profile starts private');
      expect(switchOn(tester, 'setup-guest-lists'), isFalse);
      expect(chosenWho(tester), MessagesFrom.everyone);
      expect(find.text('Private account'), findsOneWidget);
      expect(find.text('Show me on guest lists'), findsOneWidget);
      expect(find.text('Who can message me'), findsOneWidget);
      for (final c in MessagesFrom.values) {
        expect(find.byKey(Key('setup-messages-from-${c.name}')), findsOneWidget);
      }
    });

    testWidgets('Continue with nothing changed makes the profile, private as the switch showed', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
    });

    testWidgets('for someone with no profile yet, Continue makes the profile first and then applies each setting to it', (tester) async {
      await open(tester);
      await toPrivacy(tester);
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

    testWidgets('interests chosen on the step before and the privacy chosen here are saved together, once: the profile is never public on the way', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-afrobeats');
      await tap(tester, 'setup-next');
      expect(socialWrites(), isEmpty, reason: 'nothing is made before the person has seen the privacy choice');
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'private',
        'p_interests': ['afrobeats']
      });
      expect(site.forRpc('dm_privacy_set'), isEmpty);
      expect(title(tester), doneTitle);
    });

    testWidgets('Skip on the privacy step does not throw away interests that were chosen: the profile is made PRIVATE, never public', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(socialWrites(), isEmpty);
      await tap(tester, 'setup-skip');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'private',
        'p_interests': ['house']
      });
      expect(title(tester), doneTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('Skip leaves the switches on the step alone: a guest-list or messages change is not saved, and the profile is still private', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-guest-lists');
      await tap(tester, 'setup-messages-from-nobody');
      await tap(tester, 'setup-skip');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect((bodies('profile_save_personal').single as Map)['p_privacy'], 'private');
      expect(site.forRpc('guest_list_privacy_set'), isEmpty);
      expect(site.forRpc('dm_privacy_set'), isEmpty);
      expect(title(tester), doneTitle);
    });

    testWidgets('Skip with no interests chosen still makes the profile, private and with no interests', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-skip');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]});
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(title(tester), doneTitle);
    });

    testWidgets('Skip with no interests chosen, on an account with no city, just goes on: no message, no profile', (tester) async {
      site.tables['profiles'] = [account(city: null)];
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-skip');
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(socialWrites(), isEmpty);
      expect(title(tester), doneTitle);
    });

    testWidgets('Skip with no interests chosen, when the save fails, just goes on and never traps the person', (tester) async {
      site.rpcs['profile_save_personal'] = (_) => (status: 500, body: {'message': 'boom'});
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-skip');
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(title(tester), doneTitle);
    });

    testWidgets('a profile made meanwhile (on another phone) is left alone by Skip even when no interests were chosen', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: 'public', interests: ['afrobeats'])];
      await tap(tester, 'setup-skip');
      expect(socialWrites(), isEmpty);
      expect(title(tester), doneTitle);
    });

    for (final privacy in ['public', 'private']) {
      testWidgets('Skip never changes a profile that already exists: a $privacy one stays $privacy', (tester) async {
        mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: privacy, interests: ['afrobeats'])];
        await open(tester);
        await toPrivacy(tester);
        await tap(tester, 'setup-skip');
        expect(socialWrites(), isEmpty);
        expect(title(tester), doneTitle);
      });
    }

    testWidgets('a profile made meanwhile (on another phone) is not made private by Skip: it is left exactly as it is', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: 'public', interests: ['afrobeats'])];
      await tap(tester, 'setup-skip');
      expect(socialWrites(), isEmpty);
      expect(title(tester), doneTitle);
    });

    testWidgets('Skip after a failed Continue still makes the profile private, whatever the switch showed', (tester) async {
      var fail = true;
      site.rpcs['profile_save_personal'] = (b) => fail
          ? (status: 500, body: {'message': 'boom'})
          : ok(profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: b['p_privacy'] as String, interests: [for (final i in b['p_interests'] as List) i as String]));
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-private');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your profile. Check your connection and try again.');
      expect((bodies('profile_save_personal').last as Map)['p_privacy'], 'public', reason: 'Continue sent what the screen showed');

      fail = false;
      await tap(tester, 'setup-skip');
      expect((bodies('profile_save_personal').last as Map)['p_privacy'], 'private');
      expect(title(tester), doneTitle);
    });

    testWidgets('Continue keeps the person\'s own choice: the switch left on is private, turned off is public', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect((bodies('profile_save_personal').single as Map)['p_privacy'], 'private');
    });

    testWidgets('turning the switch off and pressing Continue makes a public profile, even with nothing else chosen', (tester) async {
      await open(tester);
      await toPrivacy(tester);
      await tap(tester, 'setup-private');
      expect(switchOn(tester, 'setup-private'), isFalse);
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {'p_privacy': 'public', 'p_interests': <String>[]});
      expect(title(tester), doneTitle);
    });

    testWidgets('Continue with nothing changed saves nothing for someone who already has a profile', (tester) async {
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true, privacy: 'public', interests: ['afrobeats'])];
      await open(tester);
      await toPrivacy(tester);
      expect(switchOn(tester, 'setup-private'), isFalse, reason: 'the switch shows what they chose, not the default for a new profile');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('closing the app on the privacy step, or going Back, leaves no profile at all', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-back');
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(socialWrites(), isEmpty);
      expect(site.forRpc('profile_save_personal'), isEmpty);
    });

    testWidgets('going Back to the interests and on again keeps what was chosen and sends nothing; taking them all off leaves nothing to save', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-back');
      expect(title(tester), interestsTitle);
      expect(chipOn(tester, 'house'), isTrue);
      expect(socialWrites(), isEmpty);
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      expect(title(tester), privacyTitle);
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(bodies('profile_save_personal').single, {'p_privacy': 'private', 'p_interests': <String>[]}, reason: 'the interests were taken off again, so the profile is made without any');
    });

    testWidgets('interests that were chosen but skipped past are not saved by the privacy step', (tester) async {
      await open(tester);
      await toInterests(tester);
      await tap(tester, 'setup-interest-afrobeats');
      await tap(tester, 'setup-skip');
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
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(site.forRpc('dm_privacy'), isEmpty);
    });

    testWidgets('a failure part way is told plainly, and trying again sends only what is left', (tester) async {
      var failMessages = true;
      site.rpcs['dm_privacy_set'] = (b) => failMessages ? raised('Choose who can message you.') : ok({'who': b['p_who']});
      await open(tester);
      await toPrivacy(tester);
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
      await settleCalls(tester);
      expect(title(tester), interestsTitle);
      expect(progress(tester), '3 of 5');
      signal.answer.complete(AgeAnswer.adult);
      await tester.pump();
      expect(title(tester), interestsTitle, reason: 'the phone agreeing again changes nothing');
    });

    testWidgets('when nothing is remembered (a new account), the age check follows the city, and no social step was ever shown', (tester) async {
      final memory = _SlowMemory();
      final phone = _Phone();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(phone)]);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      memory.answer.complete(false);
      await tester.pump();
      await tester.pump();
      expect(title(tester), ageTitle);
      expect(progress(tester), 'Step 3');
      expect(phone.asked, 0, reason: 'the phone is asked when the person taps, not before');
      expect(site.forRpc('profile_my_profiles'), isEmpty);
    });

    testWidgets('someone who is early on a step before it is known sees the steps arrive in the count, never leave it', (tester) async {
      final memory = _SlowMemory();
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(_SlowSignal())]);
      expect(progress(tester), 'Step 1');
      memory.answer.complete(true);
      await tester.pump();
      await tester.pump();
      await settleCalls(tester);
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
      await settleCalls(tester);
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
      await settleCalls(tester);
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
      expect(find.byKey(const Key('age-card')), findsNothing, reason: 'a "no" from the phone is not asked about again in the walkthrough');
      await tap(tester, 'setup-back');
      expect(title(tester), 'Where do you go out?');
    });
  });

  group('the age check in the walkthrough', () {
    /// To the age step of a new account.
    Future<void> toAge(WidgetTester tester) async {
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), ageTitle);
    }

    testWidgets('a new account is offered it after the city; the phone is asked only when they tap, and there is no date of birth to type', (tester) async {
      final phone = _Phone();
      await openNew(tester, phone);
      expect(progress(tester), 'Step 1');
      await toAge(tester);
      expect(progress(tester), 'Step 3', reason: 'what follows depends on the answer, so no count yet');
      expect(find.byType(AgeCheckCard), findsOneWidget);
      expect(find.text('Social is for 18 and over'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const Key('setup-next')), findsNothing, reason: 'Skip is the way on until there is an answer');
      expect(phone.asked, 0);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('a yes opens interests and privacy; only the yes is kept, on the phone, and nothing about it goes to BottlesUp', (tester) async {
      final phone = _Phone([AgeAnswer.adult]);
      final memory = await openNew(tester, phone);
      await toAge(tester);
      await tap(tester, 'age-check');
      expect(phone.asked, 1);
      expect(title(tester), interestsTitle);
      expect(progress(tester), '3 of 5');
      expect(memory.remembered, [true]);
      expect(find.byKey(const Key('age-card')), findsNothing);
      // The website was asked for the switches and for the person's profile, and told nothing.
      expect(site.accountUpdates, isEmpty);
      expect(site.functionRequests, isEmpty);
      expect([for (final r in site.tableRequests) r.method], everyElement('GET'));
      expect({for (final r in site.rpcRequests) r.name}, {'site_features', 'profile_my_profiles'});
      // And the rest of the walkthrough is the five steps.
      await tap(tester, 'setup-skip');
      expect(title(tester), privacyTitle);
      expect(progress(tester), '4 of 5');
    });

    for (final answer in [AgeAnswer.underage, AgeAnswer.notShared, AgeAnswer.unavailable, AgeAnswer.failed]) {
      testWidgets('an answer of $answer leaves the social side closed, says why in the check\'s own words, and the person finishes setup', (tester) async {
        final phone = _Phone([answer]);
        final memory = await openNew(tester, phone);
        await toAge(tester);
        await tap(tester, 'age-check');
        expect(textOf(tester, 'age-answer'), ageAnswerMessage(answer));
        expect(title(tester), ageTitle);
        expect(memory.remembered, isNot(contains(true)));
        expect(site.forRpc('profile_my_profiles'), isEmpty);

        await tap(tester, 'setup-next');
        expect(title(tester), doneTitle);
        expect(socialWrites(), isEmpty);
        await tap(tester, 'setup-finish');
        expect(find.byKey(const Key('home')), findsOneWidget);
      });
    }

    testWidgets('after an answer that failed, the check can be tried again, and a yes then opens the social steps', (tester) async {
      final phone = _Phone([AgeAnswer.failed, AgeAnswer.adult]);
      await openNew(tester, phone);
      await toAge(tester);
      await tap(tester, 'age-check');
      expect(textOf(tester, 'age-answer'), ageAnswerMessage(AgeAnswer.failed));
      await tap(tester, 'age-check');
      expect(phone.asked, 2);
      expect(title(tester), interestsTitle);
    });

    testWidgets('it can be skipped: the phone is never asked and the walkthrough ends', (tester) async {
      final phone = _Phone();
      await openNew(tester, phone);
      await toAge(tester);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(phone.asked, 0);
      expect(find.byKey(const Key('age-card')), findsNothing);
      await tap(tester, 'setup-back');
      expect(title(tester), ageTitle);
      await tap(tester, 'setup-back');
      expect(title(tester), 'Where do you go out?');
      expect(socialWrites(), isEmpty);
    });

    testWidgets('the phone\'s own back button leaves it too', (tester) async {
      await openNew(tester, _Phone());
      await toAge(tester);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump();
      expect(title(tester), 'Where do you go out?');
    });

    testWidgets('if the switches change under the person while they are on it (social turned off), nothing is added or taken away, and no social profile is read', (tester) async {
      await openNew(tester, _Phone());
      await toAge(tester);
      site.rpcs['site_features'] = (_) => ok(const {'social': false, 'inbox': true});
      ProviderScope.containerOf(tester.element(find.byType(SetupStepsScreen))).invalidate(featuresProvider);
      await tester.pump();
      await settleCalls(tester);
      expect(title(tester), ageTitle);
      expect(progress(tester), 'Step 3');
      expect(site.forRpc('profile_my_profiles'), isEmpty);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('someone the phone already confirmed (remembered) is not asked again', (tester) async {
      final phone = _Phone();
      final memory = _SlowMemory()..answer.complete(true);
      await open(tester, adult: false, overrides: [ageMemoryProvider.overrideWithValue(memory), ageSignalProvider.overrideWithValue(phone)]);
      expect(progress(tester), '1 of 5');
      await toInterests(tester);
      expect(find.byKey(const Key('age-card')), findsNothing);
    });

    testWidgets('the real check: only a yes is written to the phone\'s storage, and nothing else is kept', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      var said = 'underage';
      messenger.setMockMethodCallHandler(AgeSignal.channel, (call) async => said);
      addTearDown(() => messenger.setMockMethodCallHandler(AgeSignal.channel, null));
      await open(tester, adult: false);
      await toAge(tester);
      await tap(tester, 'age-check');
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      said = 'adult';
      await tap(tester, 'age-check');
      expect((await SharedPreferences.getInstance()).getKeys(), {'social_age_ok_u1'});
      expect(title(tester), interestsTitle);
    });

    test('the written list and the app\'s own list both say it is asked in the new-account steps', () {
      final says = dataCollected.firstWhere((s) => s.title == 'On your phone').lines.join(' ');
      expect(says, allOf(contains('setting up a new account'), contains('Only a "yes" is remembered'), contains('not sent to BottlesUp')));
      expect(File('docs/DATA_COLLECTED_USER_APP.md').readAsStringSync(), allOf(contains('new account'), contains('only when the person taps')));
    });
  });

  group('the username', () {
    setUp(() => site.tables['profiles'] = [account(username: null)]);

    Future<void> toUsername(WidgetTester tester) async {
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), usernameTitle);
    }

    Future<void> typeName(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('setup-username')), text);
      await tester.pump();
    }

    testWidgets('an account with none is asked for one after the city, and the count includes the step', (tester) async {
      await open(tester);
      expect(progress(tester), '1 of 6');
      await toUsername(tester);
      expect(progress(tester), '3 of 6');
      expect(find.byKey(const Key('setup-username')), findsOneWidget);
      expect(socialWrites(), isEmpty);
    });

    testWidgets('it is asked after the age check, when the phone says yes', (tester) async {
      await openNew(tester, _Phone());
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      await tap(tester, 'age-check');
      expect(title(tester), usernameTitle);
      expect(progress(tester), '3 of 6');
    });

    testWidgets('on the social-off path nobody is asked for a username', (tester) async {
      await open(tester, features: const {'social': false});
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), doneTitle);
      expect(progress(tester), '3 of 3');
      expect(find.byKey(const Key('setup-username')), findsNothing);
    });

    testWidgets('an account that has one is not asked, and its own is never read as missing because of a social profile', (tester) async {
      site.tables['profiles'] = [account(username: null)];
      mine = [profileRow(id: 'me', handle: 'dana.lee', mine: true)];
      await open(tester);
      expect(progress(tester), '1 of 5');
      await toInterests(tester);
    });

    testWidgets('the rules are the ones in "Set up your profile": what is wrong is said, and nothing is sent', (tester) async {
      await open(tester);
      await toUsername(tester);
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'Choose a username.');
      for (final (typed, said) in [
        ('ab', 'A username needs at least 3 characters.'),
        ('bad name', 'Use only letters, numbers, dots and underscores.'),
        ('admin', 'That username is not available.'),
      ]) {
        await typeName(tester, typed);
        await tap(tester, 'setup-next');
        expect(textOf(tester, 'setup-step-problem'), said, reason: typed);
      }
      expect(site.forRpc('save_my_profile'), isEmpty);
      expect(title(tester), usernameTitle);
    });

    testWidgets('whether a name is free is checked with the website as it is typed, like in "Set up your profile"', (tester) async {
      site.rpcs['handle_available'] = (b) => ok(b['p_handle'] == 'free.name');
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'taken.name');
      await tester.pump(const Duration(milliseconds: 500));
      await settleCalls(tester);
      expect(find.text('That username is not available.'), findsOneWidget);
      await typeName(tester, 'free.name');
      await tester.pump(const Duration(milliseconds: 500));
      await settleCalls(tester);
      expect(find.text('Available'), findsOneWidget);
      expect([for (final r in site.forRpc('handle_available')) r.body['p_handle']], ['taken.name', 'free.name']);
    });

    testWidgets('saving gives the account the username with its other details kept, and goes on to interests', (tester) async {
      site.tables['profiles'] = [account(username: null, bio: 'Nights out, done right.', links: {'instagram': 'dana'})];
      await open(tester);
      await toUsername(tester);
      await typeName(tester, '  Dana.Lee ');
      await tap(tester, 'setup-next');
      expect(bodies('save_my_profile').single, {
        'p_name': 'Dana Lee',
        'p_username': 'dana.lee',
        'p_city': 'Toronto',
        'p_bio': 'Nights out, done right.',
        'p_social': {'instagram': 'dana'},
      });
      expect(title(tester), interestsTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(site.forRpc('profile_save_personal'), isEmpty, reason: 'no social profile is made by choosing a username');
    });

    testWidgets('interests and privacy then do not send the details a second time, and make the profile once', (tester) async {
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-interest-house');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(socialWrites(), ['save_my_profile', 'profile_save_personal']);
      expect(bodies('profile_save_personal').single, {
        'p_privacy': 'private',
        'p_interests': ['house']
      });
    });

    testWidgets('a username the account got in the meantime is never replaced', (tester) async {
      await open(tester);
      await toUsername(tester);
      site.tables['profiles'] = [account(username: 'already.there')];
      await typeName(tester, 'new.name');
      await tap(tester, 'setup-next');
      expect(site.forRpc('save_my_profile').single.body['p_username'], 'already.there');
    });

    testWidgets('a refusal is shown in the website\'s words, the person stays, and Skip still goes on', (tester) async {
      site.rpcs['save_my_profile'] = (_) => raised('username is not available');
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'taken.name');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'Username is not available.');
      expect(title(tester), usernameTitle);
      expect(tester.widget<FilledButton>(find.byKey(const Key('setup-next'))).onPressed, isNotNull);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });

    testWidgets('a failure to save says so in plain words', (tester) async {
      site.rpcs['save_my_profile'] = (_) => (status: 500, body: {'message': 'boom'});
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your details. Check your connection and try again.');
      expect(title(tester), usernameTitle);
    });

    testWidgets('an account with no city is told to go back and add one', (tester) async {
      site.tables['profiles'] = [account(username: null, city: null)];
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsCity);
      expect(site.forRpc('save_my_profile'), isEmpty);
    });

    testWidgets('an account with no name (a phone-number account) is told the name is missing, in words that say where to add it, and Skip still goes on', (tester) async {
      site.tables['profiles'] = [account(username: null, name: null)];
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), setupNeedsName);
      expect(textOf(tester, 'setup-step-problem'), contains('name'));
      expect(textOf(tester, 'setup-step-problem'), isNot(contains('city')));
      expect(site.forRpc('save_my_profile'), isEmpty);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
    });

    testWidgets('a name the sign-in knows is used when the account row has none', (tester) async {
      site.tables['profiles'] = [account(username: null, name: null)];
      await site.signIn(createdAt: DateTime.now().toUtc().toIso8601String(), metadata: {'name': 'Dana Lee'});
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      expect(bodies('save_my_profile').single, containsPair('p_name', 'Dana Lee'));
      expect(title(tester), interestsTitle);
    });

    testWidgets('Back to the username after saving it shows the saved one and says so; another cannot be typed that would quietly not be used', (tester) async {
      await open(tester);
      await toUsername(tester);
      await typeName(tester, '  Dana.Lee ');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(site.forRpc('save_my_profile'), hasLength(1));

      await tap(tester, 'setup-back');
      expect(title(tester), 'Your username');
      expect(find.textContaining('@dana.lee'), findsOneWidget);
      final box = find.descendant(of: find.byKey(const Key('setup-username')), matching: find.byType(TextField)).first;
      expect(tester.widget<TextField>(box).enabled, isFalse);
      expect(tester.widget<TextField>(box).controller!.text, 'dana.lee');

      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(site.forRpc('save_my_profile'), hasLength(1), reason: 'Continue on a saved username sends nothing');
    });

    testWidgets('a username the account had in the meantime is what the step shows afterwards, not what was typed', (tester) async {
      await open(tester);
      await toUsername(tester);
      site.tables['profiles'] = [account(username: 'already.there')];
      await typeName(tester, 'new.name');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-back');
      expect(find.textContaining('@already.there'), findsOneWidget);
      expect(find.textContaining('new.name'), findsNothing);
    });

    testWidgets('skipping it quietly leaves out interests and privacy, which need one, and Back brings it back', (tester) async {
      await open(tester);
      await toUsername(tester);
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(progress(tester), '4 of 4');
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
      expect(socialWrites(), isEmpty);
      await tap(tester, 'setup-back');
      expect(title(tester), usernameTitle);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(progress(tester), '4 of 6');
      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-skip');
      expect(title(tester), doneTitle);
      expect(progress(tester), '6 of 6');
    });

    testWidgets('Skip on the username step with a name typed saves nothing', (tester) async {
      await open(tester);
      await toUsername(tester);
      await typeName(tester, 'dana.lee');
      await tap(tester, 'setup-skip');
      expect(socialWrites(), isEmpty);
    });

    testWidgets('while the account is still being read, Continue on the city waits, and then the step is the right one', (tester) async {
      late _SlowStart slow;
      await open(tester, overrides: [
        setupSocialServiceProvider.overrideWith((ref) => slow = _SlowStart(
              db: ref.watch(siteClientProvider),
              profiles: ref.watch(socialProfilesServiceProvider),
              inbox: ref.watch(inboxServiceProvider),
              people: ref.watch(eventPeopleServiceProvider),
            )),
      ]);
      expect(progress(tester), 'Step 1');
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(find.text('One moment...'), findsOneWidget);
      expect(title(tester), 'Where do you go out?');
      slow.start.complete(const SocialStart(hasUsername: false));
      await tester.pump();
      await tester.pump();
      expect(title(tester), usernameTitle);
      expect(progress(tester), '3 of 6');
    });

    testWidgets('the account cannot be read: the person is told, can try again, and can skip', (tester) async {
      site.tableErrors['GET profiles'] = (status: 500, body: {'message': 'failed'});
      await open(tester);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(title(tester), interestsTitle);
      expect(textOf(tester, 'setup-step-problem'), 'We could not load your details. Check your connection and try again.');
      expect(find.byKey(const Key('setup-social-retry')), findsOneWidget);
      site.tableErrors.remove('GET profiles');
      await tap(tester, 'setup-social-retry');
      expect(title(tester), usernameTitle, reason: 'with no username it is asked for before anything is picked');
    });

    testWidgets('both looks, with large text', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await open(tester, theme: AppTheme.lightTheme, darkTheme: AppTheme.darkTheme, themeMode: mode, textScale: 1.6);
        await toUsername(tester);
        expect(tester.takeException(), isNull, reason: '$mode');
        await tester.pumpWidget(const SizedBox());
        site.rpcs.remove('site_features');
      }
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

  group('what the walkthrough is made of', () {
    ProviderContainer make(Future<SiteFeatures> features, {SocialAgeState? age}) {
      final c = ProviderContainer(overrides: [
        featuresProvider.overrideWith((ref) => features),
        guestProvider.overrideWithValue(false),
        socialAgeProvider.overrideWith((ref) {
          if (age == null) throw StateError('the age check must not be started from here');
          return _Preset(age);
        }),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    Future<SetupPlan> plan(Future<SiteFeatures> features, {SocialAgeState? age, bool wait = true}) async {
      final c = make(features, age: age);
      if (wait) {
        try {
          await c.read(featuresProvider.future);
        } catch (_) {
          // an error is one of the answers
        }
      }
      return c.read(setupPlanProvider);
    }

    const switchedOn = SiteFeatures({Feature.social});

    test('unknown while the switches are being read', () async {
      expect(await plan(Completer<SiteFeatures>().future, wait: false), SetupPlan.unknown);
    });

    test('plain while social is off, or the switches could not be read, and the age check is never started', () async {
      expect(await plan(Future.value(const SiteFeatures.allOff())), SetupPlan.plain);
      expect(await plan(Future<SiteFeatures>.error(StateError('down'))), SetupPlan.plain);
    });

    test('unknown while the remembered age answer is read, or the phone is being asked', () async {
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(restoring: true)), SetupPlan.unknown);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(asking: true)), SetupPlan.unknown);
    });

    test('social once the phone has said 18 or over; until then the age check is offered, after any other answer too', () async {
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(confirmed: true)), SetupPlan.social);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState()), SetupPlan.askAge);
      expect(await plan(Future.value(switchedOn), age: const SocialAgeState(answer: AgeAnswer.underage)), SetupPlan.askAge);
    });
  });
}

/// An age check that starts in the state it is given.
class _Preset extends SocialAge {
  _Preset(SocialAgeState first) : super(const AgeSignal(), const AgeMemory(), null) {
    state = first;
  }
}
