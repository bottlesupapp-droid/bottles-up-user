import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../shared/widgets/site_widgets.dart';
import '../../../site/models/site_event.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/event_rules.dart';
import '../../../site/rules/night_rules.dart';
import '../../../site/site_error.dart';
import '../../../site/when.dart';

/// Home (the first tab), as in the design: the wordmark with the reels and notification buttons, "My Night" when there is one, the stories row, then the feed.
/// The feed is the events that are on, drawn as posts (a picture, who is hosting, what and when, from what price). Stories, reels and notifications are not
/// built, so they say "Coming soon"; nothing here saves or sends anything.
class ClassicHomeTab extends ConsumerWidget {
  const ClassicHomeTab({super.key, this.scrollController, this.now});

  final ScrollController? scrollController;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(upcomingEventsProvider);
    final bookings = ref.watch(myTableBookingsProvider).valueOrNull ?? const [];
    final orders = ref.watch(myTicketOrdersProvider).valueOrNull ?? const [];
    final clock = now ?? DateTime.now();
    final next = nextUp(bookings: bookings, orders: orders, now: clock);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(upcomingEventsProvider);
        ref.invalidate(myTableBookingsProvider);
        ref.invalidate(myTicketOrdersProvider);
        await ref.read(upcomingEventsProvider.future).catchError((_) => <SiteEvent>[]);
      },
      child: ListView(
        key: const Key('home-list'),
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top, bottom: 120),
        children: [
          const _HomeTopBar(),
          if (next != null) ClassicNightCard(next: next),
          const _StoriesRow(),
          Divider(height: 1, color: context.bu.line),
          events.when(
            skipLoadingOnRefresh: true,
            loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 80), child: Center(child: CircularProgressIndicator())),
            error: (error, _) =>
                SizedBox(height: 320, child: LoadFailed(message: error is SiteException ? error.message : loadFailedMessage('events'), onRetry: () => ref.invalidate(upcomingEventsProvider))),
            data: (all) => all.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: EmptyState(icon: Icons.event_outlined, title: 'No events right now', text: 'New events appear here as soon as they are announced.'),
                  )
                : Column(children: [for (final e in all) HomeEventPost(event: e, onTap: () => context.push('/events/${e.id}'))]),
          ),
          const _PostsSoon(),
        ],
      ),
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar();

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    Widget action(String key, IconData icon, String label, String sheetTitle, String sheetText, {bool dot = false}) => Semantics(
          button: true,
          label: '$label, coming soon',
          child: InkWell(
            key: Key(key),
            borderRadius: BorderRadius.circular(BuRadius.control),
            onTap: () => showComingSoon(context, title: sheetTitle, text: sheetText),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, size: 24, color: bu.ink),
                  if (dot)
                    Positioned(
                        right: 9, top: 9, child: Container(width: 8, height: 8, decoration: BoxDecoration(color: bu.orange, shape: BoxShape.circle, border: Border.all(color: bu.bg, width: 1.5)))),
                ],
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuSpace.l, BuSpace.s, BuSpace.s, BuSpace.s),
      child: Row(
        children: [
          const BuWordmark(height: 30),
          const Spacer(),
          action('home-reels', Ionicons.play_outline, 'Reels', 'Reels', 'Short videos from the nights people are having.'),
          action('home-notifications', Ionicons.notifications_outline, 'Notifications', 'Notifications', 'Likes, comments, follows and reminders about your nights, in one place.', dot: true),
        ],
      ),
    );
  }
}

/// "My Night" as the design draws it: a warm card with a moon, the night's date, and what it is. Only when the person has paid for something coming up.
class ClassicNightCard extends StatelessWidget {
  const ClassicNightCard({super.key, required this.next});

  final NextUp next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    final isTable = next.kind == NextUpKind.table;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.m, BuSpace.page, BuSpace.s),
      child: BuCard(
        key: const Key('my-night'),
        highlight: true,
        padding: const EdgeInsets.all(BuSpace.m + 1),
        onTap: () => context.push(isTable ? '/bookings/${next.id}' : '/tickets/${next.id}'),
        child: Row(
          children: [
            BuIconTile(icon: isTable ? Ionicons.wine : Ionicons.ticket, size: 38),
            const SizedBox(width: BuSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('My Night · ${formatWhen(next.when)}',
                      key: const Key('my-night-when'), style: theme.textTheme.titleSmall?.copyWith(color: bu.ink, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text('${next.title} · ${next.detail}', key: const Key('my-night-detail'), style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Ionicons.chevron_forward, size: 16, color: bu.ink),
          ],
        ),
      ),
    );
  }
}

/// The stories row: "Your story" with its plus, then what the row will hold. Stories are not built.
class _StoriesRow extends StatelessWidget {
  const _StoriesRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    // No fixed height: with a larger text size the row grows, instead of cutting the words off.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(BuSpace.page - 4, BuSpace.s, BuSpace.page, BuSpace.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const Key('home-your-story'),
            borderRadius: BorderRadius.circular(BuRadius.card),
            onTap: () => showComingSoon(context, title: 'Stories', text: 'Share a moment from your night, and see the nights of the people you follow.'),
            child: SizedBox(
              width: 70,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: bu.raised, border: Border.all(color: bu.line, width: 2)),
                        child: Icon(Ionicons.person, size: 26, color: bu.muted),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(color: bu.orange, shape: BoxShape.circle, border: Border.all(color: bu.bg, width: 2)),
                            child: Icon(Ionicons.add, size: 14, color: bu.onOrange)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Your story', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 1),
                ],
              ),
            ),
          ),
          const SizedBox(width: BuSpace.m),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BuComingSoonPill(),
                const SizedBox(height: 8),
                SizedBox(width: 230, child: Text('Stories from the people you follow will show here.', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One event in the feed, drawn as a post: who is hosting (its initial, its venue), the picture with the event tagged on it, then what, when and from what price.
class HomeEventPost extends StatelessWidget {
  const HomeEventPost({super.key, required this.event, required this.onTap});

  final SiteEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    final host = event.venueName.isNotEmpty ? event.venueName : (event.organizerName ?? 'BottlesUp');
    return Container(
      key: Key('post-${event.id}'),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: bu.line))),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 37,
                    height: 37,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bu.orange, const Color(0xFF8D2AFF)])),
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: bu.panel2, border: Border.all(color: bu.bg, width: 2)),
                      alignment: Alignment.center,
                      child: Text(BuInitials.of(host), style: theme.textTheme.labelSmall?.copyWith(color: bu.ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(host, style: theme.textTheme.titleSmall?.copyWith(color: bu.ink, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Ionicons.location_outline, size: 12, color: bu.muted),
                            const SizedBox(width: 3),
                            Expanded(child: Text(event.address ?? event.venueName, style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Stack(
              children: [
                NetworkPicture(url: event.picture, height: 360, width: double.infinity, radius: 0),
                Positioned(
                  left: 13,
                  bottom: 13,
                  child: Container(
                    key: Key('post-tag-${event.id}'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Ionicons.calendar_outline, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Text(event.title.toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 0.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.title, key: Key('post-title-${event.id}'), style: theme.textTheme.titleMedium?.copyWith(color: bu.ink), maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(formatWhen(event.start), key: Key('post-when-${event.id}'), style: theme.textTheme.bodyMedium?.copyWith(color: bu.orangeSoft)),
                      ],
                    ),
                  ),
                  const SizedBox(width: BuSpace.m),
                  Text(priceLabelFor(event), key: Key('post-price-${event.id}'), style: theme.textTheme.titleSmall?.copyWith(color: bu.orange, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the feed's own posts will be.
class _PostsSoon extends StatelessWidget {
  const _PostsSoon();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.xl, BuSpace.page, 0),
      child: BuCard(
        key: const Key('home-posts-soon'),
        child: Row(
          children: [
            const BuIconTile(icon: Ionicons.images_outline, size: 40),
            const SizedBox(width: BuSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Posts from the community', style: theme.textTheme.titleSmall?.copyWith(color: bu.ink, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text('Photos and videos from other people\'s nights will join the feed.', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted)),
                ],
              ),
            ),
            const SizedBox(width: BuSpace.s),
            const BuComingSoonPill(),
          ],
        ),
      ),
    );
  }
}

/// Initials of a name: "Nova Room" is "NR", "Afterdark" is "AF".
abstract final class BuInitials {
  static String of(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }
}
