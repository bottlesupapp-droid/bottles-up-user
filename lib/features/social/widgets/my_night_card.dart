import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../site/providers/site_providers.dart';
import '../../../site/rules/night_rules.dart';
import '../../../site/when.dart';

/// "Your next night": the soonest table or tickets the person has paid for, one tap from its page (the guests, the bottles, the QR). Nothing when there is none.
class MyNightCard extends ConsumerWidget {
  const MyNightCard({super.key, this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myTableBookingsProvider).valueOrNull ?? const [];
    final orders = ref.watch(myTicketOrdersProvider).valueOrNull ?? const [];
    final next = nextUp(bookings: bookings, orders: orders, now: now ?? DateTime.now());
    if (next == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final bu = context.bu;
    final isTable = next.kind == NextUpKind.table;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.s, BuSpace.page, BuSpace.s),
      child: BuCard(
        key: const Key('my-night'),
        highlight: true,
        padding: const EdgeInsets.all(BuSpace.m),
        onTap: () => context.push(isTable ? '/bookings/${next.id}' : '/tickets/${next.id}'),
        child: Row(children: [
          BuIconTile(icon: isTable ? Icons.table_restaurant_outlined : Icons.confirmation_number_outlined, size: 48),
          const SizedBox(width: BuSpace.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your next night', style: theme.textTheme.labelMedium?.copyWith(color: bu.orangeText, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(next.title, key: const Key('my-night-title'), style: theme.textTheme.titleMedium),
              Text('${formatWhen(next.when)} · ${next.detail}', key: const Key('my-night-detail'), style: theme.textTheme.bodySmall),
            ]),
          ),
          Icon(Icons.chevron_right, color: bu.muted),
        ]),
      ),
    );
  }
}
