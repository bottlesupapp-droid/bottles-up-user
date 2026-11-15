import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';

/// The Create button's sheet, as in the design: what a person can share (a post, a story, a reel). None of it is built yet, so each line says "Coming soon" and
/// tells what it will do when tapped. Nothing here saves or sends anything.
Future<void> showCreateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final bu = sheetContext.bu;
      Widget option(String key, IconData icon, String title, String text) => BuCard(
            key: Key(key),
            margin: const EdgeInsets.only(bottom: BuSpace.s),
            padding: const EdgeInsets.symmetric(horizontal: BuSpace.m, vertical: BuSpace.m),
            onTap: () {
              Navigator.of(sheetContext).pop();
              showComingSoon(context, title: title, text: text);
            },
            child: Row(
              children: [
                BuIconTile(icon: icon, size: 40),
                const SizedBox(width: BuSpace.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(text, style: theme.textTheme.bodySmall?.copyWith(color: bu.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: BuSpace.s),
                const BuComingSoonPill(),
              ],
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.s, BuSpace.page, BuSpace.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BuEyebrow('Create'),
              const SizedBox(height: 4),
              Semantics(header: true, child: Text('Share the night', style: theme.textTheme.headlineMedium)),
              const SizedBox(height: BuSpace.l),
              option('create-post', Ionicons.image_outline, 'Post', 'Photos from your night, tagged to the venue.'),
              option('create-story', Ionicons.add_circle_outline, 'Story', 'A moment that stays for a day.'),
              option('create-reel', Ionicons.videocam_outline, 'Reel', 'A short video of the night.'),
            ],
          ),
        ),
      );
    },
  );
}
