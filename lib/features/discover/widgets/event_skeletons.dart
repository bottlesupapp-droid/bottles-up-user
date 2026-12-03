import 'package:flutter/material.dart';

import '../../../shared/widgets/flyer.dart';
import '../../../shared/widgets/skeleton.dart';

/// The event page while it loads: the shape of the page (picture, title, when and where, a few lines, the tickets) instead of a lone spinner.
class EventPageSkeleton extends StatelessWidget {
  const EventPageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        key: const Key('event-loading'),
        physics: const NeverScrollableScrollPhysics(),
        children: const [
          SkeletonBox(height: FlyerImage.loadingHeight, radius: 0),
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 70, height: 12),
                SizedBox(height: 10),
                SkeletonBox(width: 240, height: 24),
                SizedBox(height: 16),
                SkeletonBox(width: 190, height: 14),
                SizedBox(height: 10),
                SkeletonBox(width: 230, height: 14),
                SizedBox(height: 10),
                SkeletonBox(width: 150, height: 14),
                SizedBox(height: 22),
                SkeletonLines(lines: 4),
                SizedBox(height: 28),
                SkeletonBox(width: 80, height: 18),
                SizedBox(height: 12),
                SkeletonBox(height: 64, radius: 12),
                SizedBox(height: 10),
                SkeletonBox(height: 64, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The events list while it loads: the heading and a few cards.
class EventsListSkeleton extends StatelessWidget {
  const EventsListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        key: const Key('events-loading'),
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          const SkeletonBox(width: 120, height: 28),
          const SizedBox(height: 16),
          const SkeletonBox(height: 52, radius: 14),
          const SizedBox(height: 20),
          for (var i = 0; i < 3; i++) ...[
            const SkeletonBox(height: 170, radius: 16),
            const SizedBox(height: 10),
            const SkeletonBox(width: 200, height: 16),
            const SizedBox(height: 8),
            const SkeletonBox(width: 140, height: 12),
            const SizedBox(height: 22),
          ],
        ],
      ),
    );
  }
}
