/// Invitations to an event between friends, and the people suggested to follow (the website's `event_invite_*` and `profile_suggestions`).
import 'social_profile.dart';

String? _text(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

String? _https(Object? v) {
  final s = _text(v);
  return s != null && s.startsWith('https://') ? s : null;
}

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Someone who follows you, who can be invited.
class InviteFriend {
  const InviteFriend({required this.id, required this.name, required this.handle, required this.invited, this.avatarUrl});

  final String id;
  final String name;
  final String handle;
  final String? avatarUrl;
  final bool invited;
}

List<InviteFriend> parseInviteFriends(Object? json) {
  if (json is! List) return const [];
  return [
    for (final row in json)
      if (row is Map)
        if ((_text(row['id']), _text(row['handle'])) case (final id?, final handle?))
          InviteFriend(id: id, handle: handle, name: _text(row['display_name']) ?? handle, avatarUrl: _https(row['avatar_url']), invited: row['invited'] == true),
  ];
}

/// An invitation somebody sent you.
class EventInvite {
  const EventInvite({
    required this.id,
    required this.fromName,
    required this.eventId,
    required this.title,
    required this.start,
    required this.declined,
    required this.going,
    this.fromHandle,
    this.fromAvatarUrl,
    this.venueName,
    this.coverUrl,
  });

  final String id;
  final String fromName;
  final String? fromHandle;
  final String? fromAvatarUrl;
  final String eventId;
  final String title;
  final String? venueName;
  final String? coverUrl;
  final DateTime start;
  final bool declined;

  /// You hold a paid ticket for it.
  final bool going;

  /// Still waiting for you: neither declined nor bought.
  bool get pending => !declined && !going;
}

List<EventInvite> parseEventInvites(Object? json) {
  if (json is! List) return const [];
  final out = <EventInvite>[];
  for (final row in json) {
    if (row is! Map || row['event'] is! Map) continue;
    final event = row['event'] as Map;
    final from = row['from'] is Map ? row['from'] as Map : const {};
    final id = _text(row['invite_id']);
    final eventId = _text(event['id']);
    final title = _text(event['title']);
    final start = _time(event['start_date']);
    final name = _text(from['display_name']) ?? _text(from['handle']);
    if (id == null || eventId == null || title == null || start == null || name == null) continue;
    out.add(EventInvite(
      id: id,
      fromName: name,
      fromHandle: _text(from['handle']),
      fromAvatarUrl: _https(from['avatar_url']),
      eventId: eventId,
      title: title,
      venueName: _text(event['venue_name']),
      coverUrl: _https(event['cover_image_url']),
      start: start,
      declined: row['declined'] == true,
      going: row['going'] == true,
    ));
  }
  return out;
}

/// A profile suggested to follow, with why.
class SuggestedProfile {
  const SuggestedProfile({required this.profile, required this.reason});

  final SocialProfile profile;
  final String reason;
}

String suggestionReason(Object? json) {
  final r = json is Map ? json : const {};
  switch (r['kind']) {
    case 'follows_you':
      return 'Follows you';
    case 'followed_by':
      final name = _text(r['name']);
      if (name == null) break;
      final others = r['others'] is num ? (r['others'] as num).toInt() : 0;
      return others <= 0 ? 'Followed by $name' : 'Followed by $name and $others ${others == 1 ? 'other' : 'others'}';
    case 'city':
      return 'In your city';
  }
  return 'Popular on BottlesUp';
}

List<SuggestedProfile> parseSuggestions(Object? json) {
  if (json is! List) return const [];
  return [
    for (final row in json)
      if (row is Map)
        if (parseSocialProfile(row) case final profile?) SuggestedProfile(profile: profile, reason: suggestionReason(row['reason'])),
  ];
}
