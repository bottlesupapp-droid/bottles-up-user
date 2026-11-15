import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';

/// The profile's highlights (Recaps, Members, the city, New) as circles, as in the design. They are not built, so each says "Coming soon" when tapped; nothing here
/// saves or sends anything.
class ClassicProfileHighlights extends StatelessWidget {
  const ClassicProfileHighlights({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    Widget circle(String key, IconData icon, String label, String text) => Padding(
          padding: const EdgeInsets.only(right: BuSpace.l),
          child: InkWell(
            key: Key(key),
            borderRadius: BorderRadius.circular(BuRadius.card),
            onTap: () => showComingSoon(context, title: label, text: text),
            child: SizedBox(
              width: 72,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: bu.panel2, border: Border.all(color: bu.line, width: 2)),
                    child: Icon(icon, size: 24, color: bu.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(label, style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
        );
    return Column(
      key: const Key('profile-highlights'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(BuSpace.page, 0, BuSpace.page, BuSpace.s),
          child: Row(children: [BuEyebrow('Highlights'), SizedBox(width: BuSpace.s), BuComingSoonPill()]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: BuSpace.page),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              circle('highlight-recaps', Ionicons.film_outline, 'Recaps', 'Your best moments from each night, kept on your profile.'),
              circle('highlight-members', Ionicons.people_outline, 'Members', 'The people you go out with, in one place.'),
              circle('highlight-city', Ionicons.location_outline, 'Toronto', 'Your nights out in your city.'),
              circle('highlight-new', Ionicons.add, 'New', 'Make a highlight from your posts and stories.'),
            ],
          ),
        ),
      ],
    );
  }
}

/// The profile's grid of posts, with the design's four views (posts, reels, reposts and tagged). None of it is built, so the grid says "Coming soon" and each view
/// does too. Nothing here saves or sends anything.
class ClassicProfilePosts extends StatelessWidget {
  const ClassicProfilePosts({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    Widget view(String key, IconData icon, String label, String text, {bool selected = false}) => Expanded(
          child: InkWell(
            key: Key(key),
            onTap: selected ? null : () => showComingSoon(context, title: label, text: text),
            child: Container(
              height: 48,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: selected ? bu.orange : bu.line, width: selected ? 2 : 1))),
              child: Semantics(label: selected ? label : '$label, coming soon', child: Icon(icon, size: 22, color: selected ? bu.ink : bu.muted)),
            ),
          ),
        );
    return Column(
      key: const Key('profile-posts'),
      children: [
        Row(
          children: [
            view('posts-grid', Ionicons.grid_outline, 'Posts', 'Your posts, in a grid.', selected: true),
            view('posts-reels', Ionicons.play_outline, 'Reels', 'Your short videos.'),
            view('posts-reposts', Ionicons.repeat_outline, 'Reposts', 'Posts you shared from other people.'),
            view('posts-tagged', Ionicons.pricetag_outline, 'Tagged', 'Posts other people tagged you in.'),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.l, BuSpace.page, 0),
          child: BuCard(
            key: const Key('profile-posts-soon'),
            padding: const EdgeInsets.all(BuSpace.l),
            child: Row(
              children: [
                const BuIconTile(icon: Ionicons.images_outline, size: 40),
                const SizedBox(width: BuSpace.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your posts', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text('Photos and videos from your nights will fill this grid.', style: theme.textTheme.bodySmall?.copyWith(color: bu.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: BuSpace.s),
                const BuComingSoonPill(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
