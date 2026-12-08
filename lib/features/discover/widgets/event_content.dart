import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/bu_kit.dart';
import '../../../shared/widgets/flyer.dart';
import '../../../site/models/features.dart';
import '../../../site/models/site_event.dart';
import '../../../site/providers/site_providers.dart';
import '../../social/widgets/profile_widgets.dart';

/// The event's pictures. One picture is the flyer as it always was; with more they are swiped through, each shown whole.
class EventPhotos extends StatefulWidget {
  const EventPhotos({super.key, required this.event});

  final SiteEvent event;

  @override
  State<EventPhotos> createState() => _EventPhotosState();
}

class _EventPhotosState extends State<EventPhotos> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final first = widget.event.picture;
    final photos = <String>{if (first != null) first, ...widget.event.gallery}.toList();
    if (photos.length < 2) return FlyerImage(url: first);
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final height = size.width < size.height * 0.6 ? size.width : size.height * 0.6;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView(
            key: const Key('event-photos'),
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              for (final url in photos) ColoredBox(color: theme.colorScheme.surfaceContainerHighest, child: Center(child: FlyerImage(url: url))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            label: 'Photo ${_page + 1} of ${photos.length}',
            child: Row(
              key: const Key('event-photo-dots'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < photos.length; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i == _page ? theme.colorScheme.primary : theme.colorScheme.outlineVariant),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "22:00" as "10:00 PM"; anything else is shown as it came.
String nightTime(String time) {
  final parts = time.split(':');
  final h = parts.length == 2 ? int.tryParse(parts[0]) : null;
  final m = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (h == null || m == null) return time;
  return DateFormat('h:mm a').format(DateTime(2000, 1, 1, h, m));
}

/// The night in the organizer's order.
class YourNight extends StatelessWidget {
  const YourNight({super.key, required this.lines});

  final List<NightLine> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const Key('event-night'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BuSectionHeader(title: 'Your night'),
        const SizedBox(height: 6),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 82, child: Text(nightTime(l.time), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                Expanded(child: Text(l.title)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Who put the event on: what the event says about them, and their profile when they have one and profiles are open.
class OrganizerCard extends ConsumerWidget {
  const OrganizerCard({super.key, required this.event});

  final SiteEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(featureOnProvider(Feature.social)) ? ref.watch(eventOrganizerProvider(event.id)).valueOrNull : null;
    final name = event.organizerName ?? profile?.displayName;
    if (name == null || (event.organizerBio == null && profile == null)) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      key: const Key('event-organizer'),
      margin: const EdgeInsets.only(top: 20),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BuEyebrow('Organized by'),
            const SizedBox(height: 4),
            Row(
              children: [
                Flexible(child: Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                if (event.organizerVerified) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.verified, size: 18, color: theme.colorScheme.primary, semanticLabel: 'Verified')),
              ],
            ),
            if (event.organizerBio != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(event.organizerBio!)),
            if (profile != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(key: const Key('organizer-profile'), onPressed: () => context.push('/u/${profile.handle}'), child: const Text('View profile')),
              ),
          ],
        ),
      ),
    );
  }
}

/// Other ticket holders, where the organizer has switched it on. Shown only to someone who holds a ticket (the website checks too).
class WhosGoing extends ConsumerWidget {
  const WhosGoing({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureOnProvider(Feature.social))) return const SizedBox.shrink();
    final list = ref.watch(guestListProvider(eventId)).valueOrNull;
    if (list == null || !list.available) return const SizedBox.shrink();
    // Nobody is listed until they turn it on, so say which it is. Unknown (still loading, or it failed) claims neither.
    final me = ref.watch(ownProfileProvider);
    final shown = me == null ? null : ref.watch(onGuestListsProvider(me.id)).valueOrNull;
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Column(
      key: const Key('whos-going'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const BuSectionHeader(title: "Who's going"),
        const SizedBox(height: 8),
        if (list.people.isEmpty)
          const Text('No one else is showing yet.')
        else
          InkWell(
            key: const Key('whos-going-all'),
            onTap: () => _showAll(context, list.people.length, list.count, [
              for (final p in list.people)
                ProfileTile(
                  profile: p,
                  onTap: () {
                    Navigator.of(context, rootNavigator: true).pop();
                    context.push('/u/${p.handle}');
                  },
                ),
            ]),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  for (final p in list.people.take(5)) Padding(padding: const EdgeInsets.only(right: 4), child: ProfileAvatar(profile: p, size: 36)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(list.count == 1 ? '1 person' : '${list.count} people', key: const Key('whos-going-count'))),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                switch (shown) { true => 'Other ticket holders may see you here.', false => "You're not on this list. Turn it on in Privacy.", null => '' },
                key: const Key('whos-going-me'),
                style: quiet,
              ),
            ),
            TextButton(key: const Key('whos-going-privacy'), onPressed: () => context.push('/me/settings'), child: const Text('Privacy')),
          ],
        ),
      ],
    );
  }

  void _showAll(BuildContext context, int shown, int count, List<Widget> tiles) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        showDragHandle: true,
        builder: (_) => ListView(
          key: const Key('whos-going-sheet'),
          children: [
            ...tiles,
            if (count > shown) Padding(padding: const EdgeInsets.all(16), child: Text('And ${count - shown} more.')),
          ],
        ),
      );
}
