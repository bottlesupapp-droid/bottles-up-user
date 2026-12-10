/// What the website says about a private event's address (`my_event_location`, website migration 20261211100000). The address is not in the
/// event itself: the database hands it to someone holding a ticket, from a set time, and not after the event.
class EventPlace {
  const EventPlace({this.isPrivate = false, this.hasTicket = false, this.over = false, this.showsAt, this.address});

  /// An event whose address, if it has one, is simply public.
  static const EventPlace ordinary = EventPlace();

  final bool isPrivate;
  final bool hasTicket;
  final bool over;

  /// When the ticket holder starts to see the address, in the phone's own time.
  final DateTime? showsAt;

  /// Only there once the database hands it over.
  final String? address;
}

/// Anything unexpected reads as an ordinary event, which shows nothing extra.
EventPlace parseEventPlace(Object? data) {
  if (data is! Map || data['private'] != true) return EventPlace.ordinary;
  final at = data['shows_at'];
  final address = data['address'];
  return EventPlace(
    isPrivate: true,
    hasTicket: data['has_ticket'] == true,
    over: data['over'] == true,
    // The phone's own time, as everywhere else a time from the website is shown (`parseWhen`): left as UTC it would be read out as the wrong hour.
    showsAt: at is String ? DateTime.tryParse(at)?.toLocal() : null,
    address: address is String && address.trim().isNotEmpty ? address.trim() : null,
  );
}
