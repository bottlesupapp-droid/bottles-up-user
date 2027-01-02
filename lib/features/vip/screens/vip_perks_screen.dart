import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../shared/widgets/site_widgets.dart';
import '../../../site/models/vip.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';
import '../../../site/when.dart';

/// The VIP memberships venues have given this person, with what each one includes and the code to show at the door. A venue keeps its own
/// list; nothing here can change it.
class VipPerksScreen extends ConsumerWidget {
  const VipPerksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memberships = ref.watch(myVipProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('VIP perks')),
      body: memberships.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadFailed(message: e is SiteException ? e.message : loadFailedMessage('your VIP perks'), onRetry: () => ref.invalidate(myVipProvider)),
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myVipProvider);
            await ref.read(myVipProvider.future).catchError((_) => <VipMembership>[]);
          },
          child: ListView(
            key: const Key('vip-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.m, BuSpace.page, 96),
            children: [
              if (list.isEmpty)
                const SizedBox(height: 420, child: EmptyState(icon: Icons.workspace_premium_outlined, title: 'No VIP perks', text: 'When a venue adds you to its VIP list with your e-mail address, your perks appear here.'))
              else
                for (final m in list) _Membership(m),
            ],
          ),
        ),
      ),
    );
  }
}

class _Membership extends StatelessWidget {
  const _Membership(this.m);

  final VipMembership m;

  void _showCode(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${m.tier} at ${m.venueName}', style: Theme.of(c).textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Text(m.code, key: const Key('vip-code'), style: Theme.of(c).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 6)),
              const SizedBox(height: 12),
              Text('Say this code or your name at the door.', style: Theme.of(c).textTheme.bodyMedium, textAlign: TextAlign.center),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: context.bu.muted);
    final facts = [
      if (m.upcoming && m.since != null) 'Starts ${formatDay(m.since!)}' else if (m.since != null) 'Member since ${formatDay(m.since!)}',
      if (m.validUntil != null) 'until ${formatDay(m.validUntil!)}',
      if (m.host != null) 'your host ${m.host}',
    ].join(' · ');
    return Card(
      key: Key('vip-${m.id}'),
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (m.venueImage != null) NetworkPicture(url: m.venueImage, height: 120, width: double.infinity),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            BuStatusPill(m.tier, tone: BuTone.attention),
            const SizedBox(height: 8),
            Text(m.venueName, style: theme.textTheme.titleLarge),
            if (facts.isNotEmpty) Text(facts, key: Key('vip-facts-${m.id}'), style: muted),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(key: Key('vip-show-${m.id}'), onPressed: () => _showCode(context), icon: const Icon(Icons.badge_outlined), label: const Text('Show at the door'))),
            const SizedBox(height: 16),
            Row(children: [
              Text('Your perks', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              if (m.perks.isNotEmpty) Text('${m.ready} ready to use', key: Key('vip-ready-${m.id}'), style: muted),
            ]),
            if (m.perks.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${m.venueName} has not listed any perks yet.', style: muted)),
            for (final p in m.perks)
              Padding(
                key: Key('vip-perk-${p.id}'),
                padding: const EdgeInsets.only(top: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.label, style: theme.textTheme.bodyLarge),
                      Text('${p.kindLabel} · ${p.leftLine}', style: muted),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  BuStatusPill(m.upcoming ? 'Not yet' : p.status, tone: BuTone.neutral),
                ]),
              ),
            const SizedBox(height: 16),
            Text('Your perks are set by ${m.venueName}. At the door or at your table, the staff look you up and mark a perk as used. A VIP perk does not replace a ticket for a ticketed event.', style: muted),
          ]),
        ),
      ]),
    );
  }
}
