import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/bu_kit.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../site/providers/site_providers.dart';
import '../../auth/widgets/add_email_panel.dart';
import '../../auth/widgets/sign_in_prompt.dart';
import '../../main_navigation/providers/nav_index_provider.dart';
import '../../tickets_site/screens/my_tickets_screen.dart';
import 'my_table_bookings_screen.dart';

/// My Night: the tickets bought for events, and the VIP tables booked, one switch apart.
class BookingsTab extends ConsumerWidget {
  const BookingsTab({super.key, this.scrollController, this.now, this.showTitle = true});

  final ScrollController? scrollController;
  final DateTime? now;

  /// The big "My Night" heading: off when the tab is inside a page that has a title of its own.
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final segment = ref.watch(bookingsSegmentProvider);
    final needsEmail = ref.watch(needsAccountEmailProvider);
    final guest = ref.watch(guestProvider);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          if (showTitle)
            const Padding(
              padding: EdgeInsets.fromLTRB(BuSpace.page, BuSpace.l, BuSpace.page, BuSpace.s),
              child: BuPageHeader(key: Key('my-night-heading'), eyebrow: 'Yours', title: 'My Night'),
            )
          else
            const SizedBox(height: 8),
          if (guest)
            const Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: 120),
                child: SignInPrompt(icon: Icons.confirmation_number_outlined, title: 'Sign in to see My Night', text: 'Your tickets and tables appear here, with the code to show at the door.'),
              ),
            )
          else if (needsEmail)
            const Expanded(child: AddEmailPanel(why: 'Your tickets and tables are found by e-mail, so your account needs an address to show them.'))
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: BuSpace.page),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<BookingsSegment>(
                  key: const Key('bookings-segments'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: BookingsSegment.tickets, label: Text('Tickets', key: Key('segment-tickets')), icon: Icon(Icons.confirmation_number_outlined)),
                    ButtonSegment(value: BookingsSegment.tables, label: Text('Tables', key: Key('segment-tables')), icon: Icon(Icons.table_restaurant_outlined)),
                  ],
                  selected: {segment},
                  onSelectionChanged: (s) => ref.read(bookingsSegmentProvider.notifier).state = s.first,
                ),
              ),
            ),
            Expanded(
              child: segment == BookingsSegment.tickets
                  ? MyTicketsScreen(key: const Key('tickets-list'), scrollController: scrollController, embedded: true, now: now)
                  : MyTableBookingsScreen(key: const Key('tables-list-mine'), scrollController: scrollController, embedded: true, now: now),
            ),
          ],
        ],
      ),
    );
  }
}
