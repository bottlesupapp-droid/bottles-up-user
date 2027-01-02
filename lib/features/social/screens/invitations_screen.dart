import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../shared/widgets/site_widgets.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';
import '../../../site/when.dart';
import '../widgets/invite_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Invitations friends have sent, for events that are not over.
class InvitationsScreen extends ConsumerWidget {
  const InvitationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ActorGate(
      title: 'Invitations',
      builder: (context, actor) {
        final invites = ref.watch(myInvitesProvider);
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('Invitations')),
          body: invites.when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => LoadFailed(message: e is SiteException ? e.message : loadFailedMessage('your invitations'), onRetry: () => ref.invalidate(myInvitesProvider)),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.mail_outline,
                    title: actor.isBusiness ? 'Switch to your own profile' : 'No invitations',
                    text: actor.isBusiness ? 'Invitations come to people, not businesses.' : 'Invitations from friends appear here.',
                  )
                : ListView(key: const Key('invites-list'), padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.m, BuSpace.page, 96), children: [
                    for (final i in list)
                      Card(
                        key: Key('invite-card-${i.id}'),
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push('/events/${i.eventId}'),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                InviteFace(name: i.fromName, url: i.fromAvatarUrl, size: 32),
                                const SizedBox(width: 10),
                                Expanded(child: Text('${i.fromName} invited you')),
                              ]),
                              const SizedBox(height: 10),
                              Row(children: [
                                if (i.coverUrl != null) ...[ClipRRect(borderRadius: BorderRadius.circular(8), child: NetworkPicture(url: i.coverUrl, width: 56, height: 56)), const SizedBox(width: 10)],
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(i.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                                    Text([formatWhen(i.start), if (i.venueName != null) i.venueName!].join(' · '), style: theme.textTheme.bodySmall),
                                  ]),
                                ),
                              ]),
                              const SizedBox(height: 8),
                              if (i.going)
                                const BuStatusPill('You\'re going', tone: BuTone.good)
                              else if (i.declined)
                                const BuStatusPill('Not going', tone: BuTone.neutral)
                              else
                                Row(children: [
                                  FilledButton(key: Key('invite-view-${i.id}'), onPressed: () => context.push('/events/${i.eventId}'), child: const Text('See the event')),
                                  const SizedBox(width: 8),
                                  TextButton(key: Key('invite-decline-${i.id}'), onPressed: () => declineInvite(context, ref, i), child: const Text('Not going')),
                                ]),
                            ]),
                          ),
                        ),
                      ),
                  ]),
          ),
        );
      },
    );
  }
}
