import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../site/models/review.dart';
import '../../social/widgets/reviews_widgets.dart';
import '../../social/widgets/invite_widgets.dart';

import '../../../shared/widgets/site_widgets.dart';
import '../../../site/models/site_event.dart';
import '../../../site/models/ticket_order.dart';
import '../../../site/money.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/event_rules.dart';
import '../../../site/rules/table_rules.dart';
import '../../../site/rules/ticket_rules.dart';
import '../../../site/site_config.dart';
import '../../../site/site_error.dart';
import '../../../site/when.dart';
import '../logic/calendar.dart';
import '../widgets/event_content.dart';
import '../widgets/event_description.dart';
import '../widgets/event_skeletons.dart';
import '../widgets/private_address.dart';

/// One event: the picture, when and where, the ticket types with what is left (above the long text, so they are found without hunting), then what it is, who plays and what to know.
/// Someone who already has a ticket is told so first. Reads the website's published event and its ticket types, so it always shows what the website shows.
class EventPageScreen extends ConsumerStatefulWidget {
  const EventPageScreen({super.key, required this.eventId, this.onBuy, this.onBookTable, this.onShowTicket, this.share});

  final String eventId;

  /// Where "Get tickets" goes. The app opens the purchase; tests give their own.
  final void Function(BuildContext context, SiteEvent event, TicketTier tier)? onBuy;

  /// Where "Book a table" goes: the event's venue, on the event's night. The app opens the venue page; tests give their own.
  final void Function(BuildContext context, SiteEvent event)? onBookTable;

  /// Where "Show ticket" goes for a ticket the person already has. The app opens the ticket; tests give their own.
  final void Function(BuildContext context, TicketOrder order)? onShowTicket;

  /// Shares the event's web address. Replaced in tests.
  final Future<void> Function(String text)? share;

  @override
  ConsumerState<EventPageScreen> createState() => _EventPageScreenState();
}

class _EventPageScreenState extends ConsumerState<EventPageScreen> {
  String? _tierId;

  void _buy(SiteEvent e, TicketTier t) {
    final go = widget.onBuy ?? (c, ev, tier) => c.push('/events/${ev.id}/tickets/${tier.id}');
    go(context, e, t);
  }

  Future<void> _addToCalendar(AddToCalendar add, SiteEvent e) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await add(calendarEntryFor(e));
    } catch (error) {
      logProblem('add to calendar', error);
    }
    if (!opened && mounted) messenger.showSnackBar(const SnackBar(content: Text('We could not open your calendar.')));
  }

  Future<void> _share(SiteEvent e) async {
    final text = '${e.title} · ${formatWhen(e.start)}\n${eventPageUri(e.id)}';
    await (widget.share ?? (t) => Share.share(t))(text);
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(eventProvider(widget.eventId));
    return Scaffold(
      appBar: AppBar(
        leading: homeButtonIfFirst(context),
        title: const Text('Event'),
        actions: [
          if (event.valueOrNull != null) IconButton(key: const Key('event-share'), icon: const Icon(Icons.ios_share), onPressed: () => _share(event.value!)),
        ],
      ),
      body: event.when(
        loading: () => const EventPageSkeleton(),
        error: (error, _) => LoadFailed(
          message: error is SiteException ? error.message : loadFailedMessage('this event'),
          onRetry: () => ref.invalidate(eventProvider(widget.eventId)),
        ),
        data: (e) {
          if (e == null) {
            return const EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'This event is no longer available',
              text: 'It may have been taken down. See what else is on.',
            );
          }
          return _body(e);
        },
      ),
    );
  }

  Widget _body(SiteEvent e) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final over = e.isOver(now);
    final addToCalendar = over ? null : ref.watch(addToCalendarProvider);
    TicketTier? chosen;
    for (final t in e.tiers) {
      if (t.id == _tierId) chosen = t;
    }
    final block = chosen == null ? null : tierBlock(chosen, unlocked: true);
    final extras = ref.watch(eventExtrasProvider(e.id)).valueOrNull ?? const EventExtras();
    // A ticket list that cannot be loaded only means no "You're going" box; the event itself still shows.
    final mine = over || ref.watch(guestProvider)
        ? const <TicketOrder>[]
        : [
            for (final o in ref.watch(myTicketOrdersProvider).valueOrNull ?? const <TicketOrder>[])
              if (o.eventId == e.id && o.isPaid) o,
          ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('event-page'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              EventPhotos(event: e),
              Padding(
                padding: const EdgeInsets.all(BuSpace.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (e.category != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: BuEyebrow(e.category!)),
                    Text(e.title, key: const Key('event-title'), style: theme.textTheme.displaySmall),
                    const SizedBox(height: 12),
                    _Fact(icon: Icons.calendar_today_outlined, text: formatWhen(e.start), keyName: 'event-when'),
                    if (addToCalendar != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 18),
                        child: TextButton.icon(
                          key: const Key('event-add-calendar'),
                          onPressed: () => _addToCalendar(addToCalendar, e),
                          icon: const Icon(Icons.event_available_outlined, size: 18),
                          label: const Text('Add to calendar'),
                        ),
                      ),
                    if (e.venueName.isNotEmpty) _Fact(icon: Icons.place_outlined, text: [e.venueName, if (e.address != null) e.address!].join(' · '), keyName: 'event-where'),
                    if (e.address != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 18),
                        child: TextButton.icon(
                          key: const Key('event-directions'),
                          onPressed: () => ref.read(urlOpenerProvider)(mapsSearchUri(e.address!)),
                          icon: const Icon(Icons.directions_outlined, size: 18),
                          label: const Text('Directions'),
                        ),
                      ),
                    // No public address: it may be a private one.
                    if (e.address == null && !over) PrivateAddress(eventId: e.id),
                    if (e.organizerName != null) _Fact(icon: Icons.verified_outlined, text: 'By ${e.organizerName}${e.organizerVerified ? ' (verified)' : ''}', keyName: 'event-by'),
                    if (over)
                      Container(
                        key: const Key('event-over'),
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(BuRadius.tile)),
                        child: const Text('This event has ended.'),
                      ),
                    if (mine.isNotEmpty) _Going(orders: mine, onShow: (o) => (widget.onShowTicket ?? (c, order) => c.push('/tickets/${order.id}'))(context, o)),
                    if (mine.isNotEmpty) WhosGoing(eventId: e.id),
                    EventInviteSection(eventId: e.id, over: over),
                    const SizedBox(height: 24),
                    const BuSectionHeader(eyebrow: 'On sale', title: 'Tickets'),
                    const SizedBox(height: 10),
                    if (e.tiers.isEmpty)
                      Text('Tickets for this event are not on sale yet.', key: const Key('no-tickets'), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))
                    else
                      for (final t in e.tiers)
                        _TierTile(
                          tier: t,
                          selected: t.id == _tierId,
                          disabled: over || blocksPurchase(tierBlock(t, unlocked: true)),
                          onTap: () => setState(() => _tierId = t.id),
                        ),
                    if (e.description.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      EventDescription(key: const Key('event-description'), text: e.description),
                    ],
                    if (extras.night.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      YourNight(lines: extras.night),
                    ],
                    if (e.lineup.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const BuSectionHeader(title: 'Line-up'),
                      const SizedBox(height: 6),
                      for (final a in e.lineup) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(a, key: Key('lineup-$a'))),
                    ],
                    if (e.goodToKnow.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const BuSectionHeader(title: 'Good to know'),
                      const SizedBox(height: 6),
                      for (final g in e.goodToKnow) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(g))])),
                    ],
                    if (extras.houseRules.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const BuSectionHeader(title: 'House rules'),
                      const SizedBox(height: 6),
                      for (final r in extras.houseRules) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(r))])),
                    ],
                    OrganizerCard(event: e),
                    ReviewsSection(kind: ReviewKind.event, targetId: e.id),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!over && e.venueId != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(BuSpace.page, 0, BuSpace.page, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('book-table'),
                onPressed: () => (widget.onBookTable ?? (c, ev) => c.push('/venues/${ev.venueId}?night=${dayKey(nightOfInstant(ev.start))}'))(context, e),
                icon: const Icon(Icons.table_restaurant_outlined),
                label: Text('Book a table${e.venueName.isEmpty ? '' : ' at ${e.venueName}'}'),
              ),
            ),
          ),
        if (!over && e.tiers.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.s, BuSpace.page, BuSpace.m),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('get-tickets'),
                  onPressed: chosen == null || blocksPurchase(block) ? null : () => _buy(e, chosen!),
                  child: Text(chosen == null ? 'Choose a ticket' : (saleLabel(chosen) ?? 'Get tickets · ${formatPrice(chosen.priceCents, currency: chosen.currency)}')),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// What the person already holds for this event, with the code the door scans and a way to the ticket itself.
class _Going extends StatelessWidget {
  const _Going({required this.orders, required this.onShow});

  final List<TicketOrder> orders;
  final void Function(TicketOrder order) onShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('event-going'),
      margin: const EdgeInsets.only(top: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.card), side: BorderSide(color: theme.colorScheme.primary, width: 2)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Icon(Icons.check_circle, color: theme.colorScheme.primary), const SizedBox(width: 8), Text('You\'re going', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))]),
            for (final o in orders)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${o.tierName ?? 'Ticket'} × ${o.quantity}', key: Key('going-what-${o.id}')),
                          Text(o.isUsed ? '${o.ticketCode!} · checked in' : o.ticketCode!, key: Key('going-code-${o.id}'), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    FilledButton.tonal(key: Key('going-show-${o.id}'), onPressed: () => onShow(o), child: const Text('Show ticket')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, required this.keyName});

  final IconData icon;
  final String text;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, key: Key(keyName))),
        ],
      ),
    );
  }
}

class _TierTile extends StatelessWidget {
  const _TierTile({required this.tier, required this.selected, required this.disabled, required this.onTap});

  final TicketTier tier;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    final scarce = scarcityLabel(tier);
    final sale = saleLabel(tier);
    final closed = blocksPurchase(tierBlock(tier, unlocked: true));
    final notes = <String>[
      if (tier.requiresAccessCode) 'Needs an access code',
      if (tier.isNonTransferable) 'Stays with the buyer: you get a code by email to show at the door',
    ];
    return Card(
      key: Key('tier-${tier.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? bu.orangeWash : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.card), side: BorderSide(color: selected ? bu.orange : bu.hairline, width: selected ? 1.5 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(BuRadius.card),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tier.name, style: theme.textTheme.titleMedium?.copyWith(color: closed ? theme.disabledColor : null)),
                    if (sale != null) Text(sale, key: Key('tier-sale-${tier.id}'), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
                    if (scarce != null) Text(scarce, key: Key('tier-scarcity-${tier.id}'), style: theme.textTheme.bodySmall?.copyWith(color: tier.soldOut ? theme.disabledColor : theme.colorScheme.primary)),
                    for (final n in notes) Padding(padding: const EdgeInsets.only(top: 2), child: Text(n, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
                  ],
                ),
              ),
              Text(formatPrice(tier.priceCents, currency: tier.currency), key: Key('tier-price-${tier.id}'), style: theme.textTheme.titleMedium),
              if (selected) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.check_circle, key: Key('tier-selected'))),
            ],
          ),
        ),
      ),
    );
  }
}
