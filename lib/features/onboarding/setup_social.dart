import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../site/models/inbox.dart';
import '../../site/models/social_profile.dart';
import '../../site/providers/site_providers.dart';
import '../../site/read.dart';
import '../../site/services/event_people_service.dart';
import '../../site/services/inbox_service.dart';
import '../../site/services/social_profiles_service.dart';
import '../../site/site_error.dart';

/// Things people like to go out for, offered as taps on the interests step. The website takes any words (2 to 30 characters, ten at most), so a person can add their own.
const List<({String value, String label})> setupInterestChoices = [
  (value: 'afrobeats', label: 'Afrobeats'),
  (value: 'amapiano', label: 'Amapiano'),
  (value: 'hip hop', label: 'Hip hop'),
  (value: 'r&b', label: 'R&B'),
  (value: 'house', label: 'House'),
  (value: 'techno', label: 'Techno'),
  (value: 'dancehall', label: 'Dancehall'),
  (value: 'latin', label: 'Latin'),
  (value: 'live music', label: 'Live music'),
  (value: 'rooftops', label: 'Rooftops'),
  (value: 'lounges', label: 'Lounges'),
  (value: 'day parties', label: 'Day parties'),
  (value: 'brunch', label: 'Brunch'),
  (value: 'comedy', label: 'Comedy'),
  (value: 'karaoke', label: 'Karaoke'),
  (value: 'bottle service', label: 'Bottle service'),
];

/// The most interests the website keeps (it refuses more).
const int setupMaxInterests = 10;

/// Said when the website will not make a social profile yet because the account has no username. The walkthrough asks for one first, so this is only seen if it went missing.
const String setupNeedsUsername = 'Your social profile needs a username first. Go back and choose one, or skip this for now.';

/// Said when the account's name or city is missing, the other two things the website wants before it makes a social profile: each says only what is really missing. A phone-number
/// account may have no name (the walkthrough never asks for one; it is under Profile, Edit profile).
const String setupNeedsCity = 'Your social profile needs your city first. Go back and add your city, or skip this for now.';
const String setupNeedsName = 'Your social profile needs your name first. Add it under Profile, then Edit profile, or skip this for now.';
const String setupNeedsNameAndCity = 'Your social profile needs your name and city first. Go back and add your city, and add your name under Profile, then Edit profile, or skip this for now.';

/// What the interests and privacy steps start from, and what has been saved since: the person's own social profile (none yet for a new account) and the three settings that belong to
/// it. The values are the website's own defaults when there is no profile yet.
class SocialStart {
  const SocialStart({this.profileId, this.hasUsername = true, this.detailsDone = false, this.isPrivate = false, this.interests = const [], this.who = MessagesFrom.everyone, this.onGuestLists = false});

  /// The id of the person's own social profile; null while they have none.
  final String? profileId;

  /// Whether the account has a username (the website will not make a social profile without one).
  final bool hasUsername;

  /// The account's own details have been finished in this walkthrough (`save_my_profile`), so a new social profile does not need them sent again.
  final bool detailsDone;
  final bool isPrivate;
  final List<String> interests;
  final MessagesFrom who;
  final bool onGuestLists;

  SocialStart copyWith({String? profileId, bool? hasUsername, bool? detailsDone, bool? isPrivate, List<String>? interests, MessagesFrom? who, bool? onGuestLists}) => SocialStart(
        profileId: profileId ?? this.profileId,
        hasUsername: hasUsername ?? this.hasUsername,
        detailsDone: detailsDone ?? this.detailsDone,
        isPrivate: isPrivate ?? this.isPrivate,
        interests: interests ?? this.interests,
        who: who ?? this.who,
        onGuestLists: onGuestLists ?? this.onGuestLists,
      );
}

/// Reads and writes for the two social steps. It uses only what the app already has: the website functions behind "Set up your profile" and Privacy settings, in the same order and
/// with the same words.
class SetupSocial {
  SetupSocial({required SupabaseClient db, required SocialProfilesService profiles, required InboxService inbox, required EventPeopleService people})
      : _db = db,
        _profiles = profiles,
        _inbox = inbox,
        _people = people;

  final SupabaseClient _db;
  final SocialProfilesService _profiles;
  final InboxService _inbox;
  final EventPeopleService _people;

  /// What the person already has. A failed read is thrown, never guessed: saving over a private account with the default "public" would be worse than saving nothing.
  /// [messages] says whether "who can message me" is on (it is only read, and only shown, then).
  Future<SocialStart> load({required bool messages}) async {
    final own = await ownProfile();
    if (own == null) return SocialStart(hasUsername: await _hasUsername());
    final who = messages ? await _inbox.messagesFrom(own.id) : MessagesFrom.everyone;
    final show = await _people.shownOnGuestLists(own.id);
    return SocialStart(profileId: own.id, isPrivate: own.isPrivate, interests: own.interests, who: who, onGuestLists: show);
  }

  /// The person's own (not a business) social profile as it is right now, or null if they have none. Read afresh each time; a failed read is thrown, never read as "none".
  Future<SocialProfile?> ownProfile() async {
    for (final p in await _profiles.myProfiles()) {
      if (!p.isBusiness) return p;
    }
    return null;
  }

  /// Whether the account has a username yet. A failed read is thrown: asking someone for one they already have would be worse than waiting.
  Future<bool> _hasUsername() async {
    final user = _db.auth.currentUser;
    if (user == null) throw const SiteException('Sign in first.');
    try {
      final row = await _db.from('profiles').select('username').eq('id', user.id).maybeSingle();
      return readText(row?['username']) != null;
    } catch (error) {
      logProblem('read the username for setup', error);
      throw SiteException(loadFailedMessage('your details'));
    }
  }

  /// Gives the account the username [typed], through `save_my_profile` as "Set up your profile" does (the website checks it is free and says so in its own words if it is not). That
  /// also finishes the details a social profile needs. A username the account already has is never replaced from here. Returns the username the account has now, which is what the
  /// screen shows if the person comes back to the step.
  Future<String> saveUsername(String typed) => _finishDetails(typed: typed);

  /// Saves privacy and interests on the person's own social profile. For a new profile ([isNew]) the website first wants the account's own details finished (name, username, city),
  /// which `save_my_profile` does (unless [detailsDone] says it already has); it is sent what the account already has, bio and links included, so nothing a person wrote is replaced.
  Future<SocialProfile> save({required bool isNew, bool detailsDone = false, required bool isPrivate, required List<String> interests}) async {
    if (isNew && !detailsDone) await _finishDetails();
    return _profiles.savePersonal(isPrivate: isPrivate, interests: interests);
  }

  Future<void> setMessagesFrom(String profile, MessagesFrom who) => _inbox.setMessagesFrom(actor: profile, who: who);

  Future<void> setOnGuestLists(String profile, bool show) => _people.setShownOnGuestLists(actor: profile, show: show);

  Future<String> _finishDetails({String? typed}) async {
    final user = _db.auth.currentUser;
    if (user == null) throw const SiteException('Sign in first.');
    final Map<String, dynamic>? row;
    try {
      row = await _db.from('profiles').select('name, username, city, bio, social_links').eq('id', user.id).maybeSingle();
    } catch (error) {
      logProblem('read the account details for the social profile', error);
      throw SiteException(loadFailedMessage('your details'));
    }
    final username = readText(row?['username']) ?? readText(typed);
    if (username == null) throw const SiteException(setupNeedsUsername);
    final name = readText(row?['name']) ?? readText(user.userMetadata?['full_name']) ?? readText(user.userMetadata?['name']);
    final city = readText(row?['city']);
    if (name == null && city == null) throw const SiteException(setupNeedsNameAndCity);
    if (name == null) throw const SiteException(setupNeedsName);
    if (city == null) throw const SiteException(setupNeedsCity);
    final stored = row?['social_links'];
    await _profiles.saveDetails(
      name: name,
      username: username,
      city: city,
      bio: readText(row?['bio']),
      links: {
        if (stored is Map)
          for (final e in stored.entries)
            if (e.key is String && readText(e.value) != null) e.key as String: readText(e.value)!,
      },
    );
    return username.trim().toLowerCase();
  }
}

final setupSocialServiceProvider = Provider<SetupSocial>((ref) => SetupSocial(
      db: ref.watch(siteClientProvider),
      profiles: ref.watch(socialProfilesServiceProvider),
      inbox: ref.watch(inboxServiceProvider),
      people: ref.watch(eventPeopleServiceProvider),
    ));
