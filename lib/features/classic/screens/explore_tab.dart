import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../shared/widgets/site_widgets.dart';
import '../../../site/models/review.dart';
import '../../../site/models/site_event.dart';
import '../../../site/models/venue.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/event_rules.dart';
import '../../../site/rules/table_rules.dart';
import '../../../site/site_error.dart';
import '../../discover/widgets/event_card.dart';
import '../../tables/widgets/venue_card.dart';

/// What the Explore search is looking at.
enum ExploreKind { all, events, venues }

/// Explore (the second tab), as in the design: the city and a search box, the kinds of thing to look for, how many places there are, then the cards. Events and
/// venues (VIP tables) are real; "DJs & services" and "Opportunities" are not built here, so they say "Coming soon".
class ClassicExploreTab extends ConsumerStatefulWidget {
  const ClassicExploreTab({super.key, this.scrollController, this.onOpenEvent, this.onOpenVenue});

  final ScrollController? scrollController;

  /// Where an event goes. The app opens its page; tests give their own.
  final void Function(BuildContext context, SiteEvent event)? onOpenEvent;
  final void Function(BuildContext context, Venue venue)? onOpenVenue;

  @override
  ConsumerState<ClassicExploreTab> createState() => _ClassicExploreTabState();
}

class _ClassicExploreTabState extends ConsumerState<ClassicExploreTab> {
  final _search = TextEditingController();
  ExploreKind _kind = ExploreKind.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _soon(String title, String text) => showComingSoon(context, title: title, text: text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    final events = ref.watch(upcomingEventsProvider);
    final venues = ref.watch(venuesProvider);
    final query = _search.text;

    final shownEvents = _kind == ExploreKind.venues ? const <SiteEvent>[] : filterEvents(events.valueOrNull ?? const <SiteEvent>[], query: query);
    final shownVenues = _kind == ExploreKind.events ? const <Venue>[] : filterVenues(venues.valueOrNull ?? const <Venue>[], query);
    final loading = (events.isLoading && !events.hasValue) || (venues.isLoading && !venues.hasValue);
    final failed = events.hasError && venues.hasError;
    final ratings = ref.watch(venueRatingsProvider([for (final v in shownVenues) v.id].join(','))).valueOrNull ?? const <String, VenueRating>{};
    final count = shownEvents.length + shownVenues.length;

    Widget kindChip(String key, String label, ExploreKind kind) => Padding(
          padding: const EdgeInsets.only(right: 7),
          child: ChoiceChip(key: Key(key), label: Text(label), selected: _kind == kind, onSelected: (_) => setState(() => _kind = kind)),
        );
    Widget soonChip(String key, String label, String title, String text) => Padding(
          padding: const EdgeInsets.only(right: 7),
          child: ActionChip(
            key: Key(key),
            label: Row(mainAxisSize: MainAxisSize.min, children: [Text(label), const SizedBox(width: 6), const BuComingSoonPill()]),
            onPressed: () => _soon(title, text),
          ),
        );

    Widget quickChip(String key, String label, String title, String text, {IconData? icon, bool pill = false}) => Padding(
          padding: const EdgeInsets.only(right: 7),
          child: ActionChip(
            key: Key(key),
            avatar: icon == null ? null : Icon(icon, size: 16, color: bu.ink),
            label: Row(mainAxisSize: MainAxisSize.min, children: [Text(label), if (pill) ...[const SizedBox(width: 6), const BuComingSoonPill()]]),
            onPressed: () => _soon(title, text),
          ),
        );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(upcomingEventsProvider);
        ref.invalidate(venuesProvider);
        await ref.read(upcomingEventsProvider.future).catchError((_) => <SiteEvent>[]);
      },
      child: ListView(
        key: const Key('explore-list'),
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(BuSpace.page, MediaQuery.of(context).padding.top + BuSpace.m, BuSpace.page, 120),
        children: [
          Row(
            children: [
              const BuWordmark(height: 30),
              const Spacer(),
              IconButton(
                key: const Key('explore-saved'),
                tooltip: 'Saved, coming soon',
                onPressed: () => _soon('Saved', 'Keep the events and venues you like in one list, to come back to.'),
                icon: Icon(Ionicons.bookmark_outline, color: bu.ink),
              ),
            ],
          ),
          const SizedBox(height: BuSpace.s),
          Row(
            children: [
              InkWell(
                key: const Key('explore-city'),
                borderRadius: BorderRadius.circular(BuRadius.pill),
                onTap: () => _soon('More cities', 'Pick another city to see what is on there.'),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: bu.panel2, borderRadius: BorderRadius.circular(BuRadius.pill)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Ionicons.map_outline, size: 16, color: bu.orange), const SizedBox(width: 6), Text('Toronto', style: theme.textTheme.labelLarge), const SizedBox(width: 4), Icon(Ionicons.chevron_down, size: 14, color: bu.muted)]),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('explore-search'),
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Events, venues, DJs',
                    prefixIcon: const Icon(Ionicons.search_outline, size: 18),
                    suffixIcon: query.isEmpty ? null : IconButton(key: const Key('explore-search-clear'), icon: const Icon(Ionicons.close), onPressed: () => setState(() => _search.clear())),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: BuSpace.m),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                kindChip('kind-all', 'All', ExploreKind.all),
                kindChip('kind-events', 'Events', ExploreKind.events),
                kindChip('kind-venues', 'Venues', ExploreKind.venues),
                soonChip('kind-djs', 'DJs & services', 'DJs & services', 'Find a DJ, a photographer or a host for your night, and ask them for a quote.'),
                soonChip('kind-opportunities', 'Opportunities', 'Opportunities', 'Jobs and gigs from venues and organizers, with a way to apply.'),
              ],
            ),
          ),
          const SizedBox(height: BuSpace.s),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                quickChip('quick-filters', 'Filters', 'Filters', 'Narrow the list by date, price, music and what you want to do.', icon: Ionicons.options_outline, pill: true),
                quickChip('quick-tonight', 'Tonight', 'Tonight', 'Only what is on tonight.'),
                quickChip('quick-under30', 'Under \$30', 'Under \$30', 'Only what you can get into for less than \$30.'),
                quickChip('quick-afro', 'Afro house', 'Afro house', 'Only the nights with this sound.'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: BuSpace.xs, bottom: BuSpace.m),
            child: Row(
              children: [
                Text('Recent', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted)),
                const SizedBox(width: BuSpace.s),
                const BuComingSoonPill(),
                const SizedBox(width: BuSpace.s),
                Flexible(child: Text('Your last searches will show here.', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          if (!loading && !failed)
            Padding(
              padding: const EdgeInsets.only(bottom: BuSpace.m),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$count ${count == 1 ? 'place' : 'places'}', style: theme.textTheme.titleLarge),
                        TextSpan(text: ' · Toronto', style: theme.textTheme.bodyMedium?.copyWith(color: bu.muted)),
                      ]),
                      key: const Key('explore-count'),
                    ),
                  ),
                  InkWell(
                    key: const Key('explore-sort'),
                    borderRadius: BorderRadius.circular(BuRadius.control),
                    onTap: () => _soon('Sort', 'Put the list in the order you want: best match, soonest, nearest or cheapest.'),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: bu.panel2, borderRadius: BorderRadius.circular(BuRadius.control)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [Text('Best match', style: theme.textTheme.labelLarge), const SizedBox(width: 4), Icon(Ionicons.chevron_down, size: 14, color: bu.muted)]),
                    ),
                  ),
                  const SizedBox(width: BuSpace.s),
                  InkWell(
                    key: const Key('explore-layout'),
                    borderRadius: BorderRadius.circular(BuRadius.control),
                    onTap: () => _soon('Grid and list', 'Switch between big cards and a closer, shorter list.'),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.all(BuSpace.xs),
                      decoration: BoxDecoration(color: bu.panel2, borderRadius: BorderRadius.circular(BuRadius.control)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 32, height: 32, decoration: BoxDecoration(color: bu.raised, borderRadius: BorderRadius.circular(BuRadius.control - 2)), child: Icon(Ionicons.grid_outline, size: 16, color: bu.ink)),
                        SizedBox(width: 32, height: 32, child: Icon(Ionicons.list_outline, size: 16, color: bu.muted)),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          if (loading)
            const Padding(padding: EdgeInsets.symmetric(vertical: 80), child: Center(child: CircularProgressIndicator()))
          else if (failed)
            SizedBox(
              height: 320,
              child: LoadFailed(
                message: (events.error is SiteException) ? (events.error as SiteException).message : loadFailedMessage('what is on'),
                onRetry: () {
                  ref.invalidate(upcomingEventsProvider);
                  ref.invalidate(venuesProvider);
                },
              ),
            )
          else if (count == 0)
            SizedBox(
              height: 300,
              child: EmptyState(icon: query.isEmpty ? Icons.explore_outlined : Icons.search_off, title: query.isEmpty ? 'Nothing here yet' : 'Nothing matches', text: query.isEmpty ? 'New events and venues appear here as soon as they are announced.' : 'Try a different word, or clear the search.'),
            )
          else ...[
            for (final e in shownEvents) EventCard(event: e, onTap: () => (widget.onOpenEvent ?? (c, ev) => c.push('/events/${ev.id}'))(context, e)),
            for (final v in shownVenues) VenueCard(venue: v, rating: ratings[v.id], onTap: () => (widget.onOpenVenue ?? (c, venue) => c.push('/venues/${venue.id}'))(context, v)),
          ],
        ],
      ),
    );
  }
}
