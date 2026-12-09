import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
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

/// Explore (the second tab): a search box, the kinds of thing to look for, how many places there are, then the cards: events, and venues with VIP tables. The
/// design's other controls (cities, saved, DJs, jobs, filters, sort, grid) are not built, so they are not drawn.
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          const SizedBox(height: 48, child: Align(alignment: Alignment.centerLeft, child: BuWordmark(height: 30))),
          const SizedBox(height: BuSpace.s),
          TextField(
            key: const Key('explore-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Events and venues',
              prefixIcon: const Icon(Ionicons.search_outline, size: 18),
              suffixIcon: query.isEmpty ? null : IconButton(key: const Key('explore-search-clear'), icon: const Icon(Ionicons.close), onPressed: () => setState(() => _search.clear())),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              isDense: true,
            ),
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
              ],
            ),
          ),
          const SizedBox(height: BuSpace.m),
          if (!loading && !failed)
            Padding(
              padding: const EdgeInsets.only(bottom: BuSpace.m),
              child: Text('$count ${count == 1 ? 'place' : 'places'}', key: const Key('explore-count'), style: theme.textTheme.titleLarge),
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
