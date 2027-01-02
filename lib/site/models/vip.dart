/// A person's own VIP memberships at venues (the website's `vip_mine`).
String? _text(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v');

/// A day ('YYYY-MM-DD') as a date with no time; null when missing or unreadable.
DateTime? _day(Object? v) => v is String ? DateTime.tryParse(v) : null;

class VipPerk {
  const VipPerk({required this.id, required this.kind, required this.label, required this.perNight, required this.used, this.maxUses});

  final String id;

  /// 'entry', 'service' or 'discount'.
  final String kind;
  final String label;

  /// The limit counts each night afresh; otherwise it is for the whole membership.
  final bool perNight;
  final int used;

  /// Null means no limit.
  final int? maxUses;

  int? get left => maxUses == null ? null : (maxUses! - used).clamp(0, maxUses!);
  bool get usedUp => left == 0;

  String get kindLabel => switch (kind) { 'entry' => 'Entry', 'discount' => 'Discount', _ => 'Service' };
  String get status => !usedUp ? 'Ready' : (perNight ? 'Used tonight' : 'Used up');

  /// "1 of 2 left tonight", "No limit".
  String get leftLine => maxUses == null ? 'No limit' : '$left of $maxUses left ${perNight ? 'tonight' : 'in total'}';
}

class VipMembership {
  const VipMembership({
    required this.id,
    required this.venueId,
    required this.venueName,
    required this.tier,
    required this.code,
    required this.upcoming,
    this.venueImage,
    this.since,
    this.validUntil,
    this.host,
    this.perks = const [],
  });

  final String id;
  final String venueId;
  final String venueName;
  final String tier;

  /// What the guest shows or says at the door.
  final String code;

  /// It starts on a later date.
  final bool upcoming;
  final String? venueImage;
  final DateTime? since;
  final DateTime? validUntil;

  /// The host's first name.
  final String? host;
  final List<VipPerk> perks;

  int get ready => upcoming ? 0 : perks.where((p) => !p.usedUp).length;
}

VipPerk? _perk(Object? json) {
  if (json is! Map) return null;
  final id = _text(json['perk_id']);
  final label = _text(json['label']);
  if (id == null || label == null) return null;
  return VipPerk(id: id, kind: _text(json['kind']) ?? 'service', label: label, perNight: json['period'] != 'total', used: _int(json['used']) ?? 0, maxUses: json['max_uses'] == null ? null : _int(json['max_uses']));
}

/// The memberships in the website's answer; a row that cannot be trusted (no venue, no code) is dropped.
List<VipMembership> parseVipMemberships(Object? json) {
  if (json is! List) return const [];
  final out = <VipMembership>[];
  for (final row in json) {
    if (row is! Map) continue;
    final id = _text(row['member_id']);
    final venueId = _text(row['venue_id']);
    final venue = _text(row['venue_name']);
    final code = _text(row['credential_code']);
    if (id == null || venueId == null || venue == null || code == null) continue;
    final perks = row['perks'];
    out.add(VipMembership(
      id: id,
      venueId: venueId,
      venueName: venue,
      tier: _text(row['tier']) ?? 'VIP',
      code: code,
      upcoming: row['status'] == 'upcoming',
      venueImage: _text(row['venue_image']),
      since: _day(row['since']),
      validUntil: _day(row['valid_until']),
      host: _text(row['host']),
      perks: perks is List ? [for (final p in perks) if (_perk(p) case final perk?) perk] : const [],
    ));
  }
  return out;
}
