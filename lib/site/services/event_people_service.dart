import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/social_profile.dart';
import '../site_error.dart';

/// Who else is going to an event, as the website lets this person see it. Not [available] for every reason it can be closed (the organizer
/// has not switched it on, no ticket, the event is over), which the app never needs to tell apart.
class GuestList {
  const GuestList({this.available = false, this.count = 0, this.people = const []});

  final bool available;
  final int count;
  final List<SocialProfile> people;
}

/// The people side of an event page, through the website's `event_guest_list`, `event_organizer_profile` and `guest_list_privacy`
/// functions. The website decides who is listed; nothing here filters.
class EventPeopleService {
  EventPeopleService(this._db);

  final SupabaseClient _db;

  /// A quiet read: an event page is never broken because this could not be loaded.
  Future<GuestList> guestList({required String actor, required String event}) async {
    try {
      final r = await _db.rpc('event_guest_list', params: {'p_actor': actor, 'p_event': event});
      if (r is! Map || r['available'] != true) return const GuestList();
      final people = parseSocialProfiles(r['people']);
      final count = r['count'];
      return GuestList(available: true, count: count is num ? count.toInt() : people.length, people: people);
    } catch (error) {
      logProblem('read who is going', error);
      return const GuestList();
    }
  }

  /// The organizer's own profile, when the business has one. Quiet, as above.
  Future<SocialProfile?> organizer({required String actor, required String event}) async {
    try {
      return parseSocialProfile(await _db.rpc('event_organizer_profile', params: {'p_actor': actor, 'p_event': event}));
    } catch (error) {
      logProblem('read the organizer', error);
      return null;
    }
  }

  Future<bool> shownOnGuestLists(String actor) async => _show('guest_list_privacy', {'p_actor': actor}, loadFailedMessage('your guest list setting'));

  Future<bool> setShownOnGuestLists({required String actor, required bool show}) async => _show('guest_list_privacy_set', {'p_actor': actor, 'p_show': show}, actionFailedMessage);

  Future<bool> _show(String name, Map<String, dynamic> params, String generic) async {
    final Object? r;
    try {
      r = await _db.rpc(name, params: params);
    } catch (error) {
      throw siteExceptionFromRpc(error, generic: generic);
    }
    final show = r is Map ? r['show'] : null;
    // Never guessed: saying "hidden" to someone who is listed would be worse than saying nothing.
    if (show is! bool) throw SiteException(generic);
    return show;
  }
}
