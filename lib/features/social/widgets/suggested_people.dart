import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../site/models/social_profile.dart';
import '../../../site/providers/site_providers.dart';
import 'profile_widgets.dart';

/// "Suggested for you": people and businesses to follow, each with why. Nothing at all when there is nobody to suggest, or it cannot be read.
class SuggestedPeople extends ConsumerWidget {
  const SuggestedPeople({super.key, required this.actor, this.title = 'Suggested for you'});

  final SocialProfile actor;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(suggestionsProvider(actor.id)).valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(key: const Key('suggested-people'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
      for (final s in list)
        ProfileTile(
          profile: s.profile,
          note: s.reason,
          onTap: () => context.push('/u/${s.profile.handle}'),
          trailing: SizedBox(width: 120, child: FollowButton(actor: actor, profile: s.profile, compact: true)),
        ),
    ]);
  }
}
