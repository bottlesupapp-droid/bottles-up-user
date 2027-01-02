import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../site/models/features.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/hiring_rules.dart';
import '../../../site/site_error.dart';
import '../../hire/widgets/hire_widgets.dart';
import 'age_check.dart';
import 'business_tools_card.dart';
import 'profile_widgets.dart';
import 'switcher_sheet.dart';

/// The way into the social side from the Profile tab: set up a profile, or open the one the person is acting as. Nothing shows until BottlesUp switches social on.
class SocialEntryCard extends ConsumerWidget {
  const SocialEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(socialAgeLockedProvider)) {
      return const Padding(padding: EdgeInsets.fromLTRB(BuSpace.page, 0, BuSpace.page, BuSpace.l), child: AgeCheckCard());
    }
    if (!ref.watch(featureOnProvider(Feature.social))) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final profiles = ref.watch(myProfilesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuSpace.page, 0, BuSpace.page, BuSpace.l),
      child: profiles.when(
        loading: () => const SizedBox(height: 72, child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Card(
          child: ListTile(
            key: const Key('social-entry-error'),
            title: Text(e is SiteException ? e.message : loadFailedMessage('your profile')),
            trailing: TextButton(onPressed: () => ref.invalidate(myProfilesProvider), child: const Text('Try again')),
          ),
        ),
        data: (list) {
          final actor = ref.watch(actorProfileProvider);
          if (actor == null) {
            return BuListCard(
              key: const Key('social-entry'),
              children: [
                BuListRow(
                  key: const Key('setup-prompt'),
                  icon: Icons.person_add_alt_1_outlined,
                  title: 'Set up your profile',
                  subtitle: 'Pick a username, find people and be found.',
                  onTap: () => context.push('/me/setup'),
                ),
              ],
            );
          }
          final unread = ref.watch(featureOnProvider(Feature.inbox)) ? (ref.watch(inboxCountsProvider(actor.id)).valueOrNull?.badge ?? 0) : 0;
          final card = BuCard(
            padding: const EdgeInsets.all(BuSpace.m),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ProfileAvatar(profile: actor, size: 52),
                const SizedBox(width: BuSpace.m),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(actor.displayName, key: const Key('entry-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium)),
                      if (actor.verified) ...[const SizedBox(width: 4), const VerifiedTick()],
                    ]),
                    Text('@${actor.handle}${actor.isBusiness ? ' (business)' : ''}', style: theme.textTheme.bodySmall),
                  ]),
                ),
              ]),
              const SizedBox(height: BuSpace.m),
              _Tiles(children: [
                _Tile(key: const Key('view-profile'), icon: Icons.account_circle_outlined, label: 'View profile', onTap: () => context.push('/u/${actor.handle}')),
                _Tile(key: const Key('find-people'), icon: Icons.search, label: 'Find people', onTap: () => context.push('/people')),
                if (ref.watch(featureOnProvider(Feature.inbox)))
                  _Tile(key: const Key('open-inbox'), icon: Icons.chat_bubble_outline, label: 'Messages', badge: unread, onTap: () => context.push('/inbox')),
                _Tile(key: const Key('open-bookings'), icon: Icons.confirmation_number_outlined, label: 'My Night', onTap: () => context.push('/me/bookings')),
                _Tile(key: const Key('open-feed'), icon: Icons.dynamic_feed_outlined, label: 'Home feed', onTap: () => context.push('/feed')),
                _Tile(key: const Key('open-explore'), icon: Icons.explore_outlined, label: 'Explore', onTap: () => context.push('/explore')),
                _Tile(key: const Key('open-create-post'), icon: Icons.add_box_outlined, label: 'Create', onTap: () => context.push('/create')),
                if (list.length > 1) _Tile(key: const Key('open-switcher'), icon: Icons.swap_horiz, label: 'Switch', onTap: () => showProfileSwitcher(context)),
              ]),
            ]),
          );
          return Column(key: const Key('social-entry'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            card,
            const SizedBox(height: BuSpace.m),
            BuListCard(children: [
              if (actor.isPrivate)
                BuListRow(key: const Key('open-requests'), icon: Icons.person_add_outlined, title: 'Follow requests', onTap: () => context.push('/people/requests')),
              BuListRow(key: const Key('open-saved'), icon: Icons.bookmark_border, title: 'Saved posts', onTap: () => context.push('/me/saved')),
              // A group chat is how friends plan a night together.
              if (ref.watch(featureOnProvider(Feature.inbox)) && !actor.isBusiness)
                BuListRow(key: const Key('open-new-crew'), icon: Icons.groups_outlined, title: 'Start a crew', subtitle: 'A group chat to plan nights with your people', onTap: () => context.push('/inbox/new-group')),
              if (ref.watch(featureOnProvider(Feature.marketplace)))
                BuListRow(key: const Key('open-hiring'), icon: Icons.handshake_outlined, title: 'Professionals I asked', onTap: () => context.push('/me/hiring')),
              if (ref.watch(teamsOnProvider) && isProfessional(actor))
                BuListRow(key: const Key('open-team'), icon: Icons.group_outlined, title: 'Team', onTap: () => context.push('/me/team')),
              if (ref.watch(featureOnProvider(Feature.venueHire)) && isOrganizerProfile(actor))
                BuListRow(key: const Key('open-hires'), icon: Icons.event_available_outlined, title: 'My hires', onTap: () => context.push('/me/hires')),
              if (ref.watch(featureOnProvider(Feature.venueHire)) && isVenueProfile(actor))
                BuListRow(key: const Key('open-hire-requests-link'), icon: Icons.inbox_outlined, title: 'Hire requests', onTap: () => context.push('/me/hire-requests')),
              if (ref.watch(featureOnProvider(Feature.marketplace)) && isProfessional(actor))
                BuListRow(key: const Key('open-pro-requests'), icon: Icons.assignment_outlined, title: 'Requests for me', onTap: () => context.push('/me/pro-requests')),
              if (ref.watch(featureOnProvider(Feature.marketplace)) && isProfessional(actor))
                BuListRow(key: const Key('open-services'), icon: Icons.design_services_outlined, title: 'My services', onTap: () => context.push('/me/services')),
              if (ref.watch(earningsOnProvider) && actor.isBusiness)
                BuListRow(key: const Key('open-earnings'), icon: Icons.payments_outlined, title: 'Earnings', onTap: () => context.push('/me/earnings')),
              if (ref.watch(featureOnProvider(Feature.subscriptions)) && isProfessional(actor))
                BuListRow(key: const Key('open-subscription'), icon: Icons.card_membership_outlined, title: 'Subscription', onTap: () => context.push('/me/subscription')),
              if (ref.watch(featureOnProvider(Feature.referrals)))
                BuListRow(key: const Key('open-referrals'), icon: Icons.redeem_outlined, title: 'Referrals', onTap: () => context.push('/me/referrals')),
              if (ref.watch(featureOnProvider(Feature.ranks)))
                BuListRow(key: const Key('open-recognition'), icon: Icons.emoji_events_outlined, title: 'Rank and awards', onTap: () => context.push('/me/recognition')),
              if (ref.watch(featureOnProvider(Feature.jobs)))
                BuListRow(key: const Key('open-opportunities'), icon: Icons.work_outline, title: 'Opportunities', onTap: () => context.push('/jobs')),
              if (ref.watch(featureOnProvider(Feature.jobs)))
                BuListRow(key: const Key('open-applications'), icon: Icons.description_outlined, title: 'My applications', onTap: () => context.push('/me/applications')),
              if (ref.watch(featureOnProvider(Feature.jobs)) && actor.isBusiness)
                BuListRow(key: const Key('open-jobs'), icon: Icons.work_history_outlined, title: 'My jobs', onTap: () => context.push('/me/jobs')),
              if (ref.watch(featureOnProvider(Feature.membersOnly)))
                BuListRow(key: const Key('open-members'), icon: Icons.star_border, title: 'Members Only', onTap: () => context.push('/me/members')),
              BuListRow(key: const Key('open-settings'), icon: Icons.lock_outline, title: 'Privacy and notifications', onTap: () => context.push('/me/settings')),
              BuListRow(key: const Key('open-blocked'), icon: Icons.block, title: 'Blocked profiles', onTap: () => context.push('/people/blocked')),
              BuListRow(key: const Key('open-rules'), icon: Icons.rule, title: 'Community rules', onTap: () => context.push('/rules')),
              if (list.length == 1)
                BuListRow(key: const Key('open-new-business'), icon: Icons.add_business_outlined, title: 'Create a business profile', onTap: () => context.push('/me/business/new')),
            ]),
            if (actor.isBusiness) const Padding(padding: EdgeInsets.only(top: BuSpace.m), child: BusinessToolsCard()),
          ]);
        },
      ),
    );
  }
}

/// The quick ways in, four to a row.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - 3 * BuSpace.s) / 4;
        return Wrap(spacing: BuSpace.s, runSpacing: BuSpace.s, children: [for (final c in children) SizedBox(width: width, child: c)]);
      });
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.label, required this.onTap, this.badge});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// A number of things waiting; null for a tile that never counts anything.
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final mark = Icon(icon, color: bu.orangeText);
    return Semantics(
      button: true,
      child: Material(
        color: bu.panel2,
        borderRadius: BorderRadius.circular(BuRadius.tile),
        child: InkWell(
          borderRadius: BorderRadius.circular(BuRadius.tile),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: BuSpace.m, horizontal: BuSpace.xs),
            child: Column(children: [
              if (badge == null) mark else Badge(isLabelVisible: badge! > 0, label: Text('$badge'), child: mark),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: bu.ink))),
            ]),
          ),
        ),
      ),
    );
  }
}
