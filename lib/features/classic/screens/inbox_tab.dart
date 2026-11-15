import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';

/// Inbox (the fourth tab), as the design draws it: a large heading with a compose button, a search box, and Messages and Requests. Messages are not built, so the
/// controls are shown quietly and a Coming soon card says what the Inbox will hold. Nothing here saves or sends anything.
class ClassicInboxTab extends StatelessWidget {
  const ClassicInboxTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bu = context.bu;
    return ListView(
      key: const Key('inbox-list'),
      padding: EdgeInsets.fromLTRB(BuSpace.page, MediaQuery.of(context).padding.top + BuSpace.l, BuSpace.page, 120),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Semantics(header: true, child: Text('Inbox', style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w400)))),
            IconButton(
              key: const Key('inbox-compose'),
              tooltip: 'New message, coming soon',
              onPressed: () => showComingSoon(context, title: 'New message', text: 'Write to a friend, a venue or the people at your table.'),
              icon: Icon(Ionicons.create_outline, color: bu.orange),
            ),
          ],
        ),
        const SizedBox(height: BuSpace.m),
        Opacity(
          opacity: 0.6,
          child: IgnorePointer(
            child: BuCard(
              padding: const EdgeInsets.symmetric(horizontal: BuSpace.m, vertical: 13),
              child: Row(children: [Icon(Ionicons.search_outline, size: 18, color: bu.muted), const SizedBox(width: 10), Text('Search names or messages', style: theme.textTheme.bodyMedium?.copyWith(color: bu.muted))]),
            ),
          ),
        ),
        const SizedBox(height: BuSpace.l),
        const Row(
          children: [
            Expanded(child: _Tab('Messages', true)),
            Expanded(child: _Tab('Requests', false)),
          ],
        ),
        const SizedBox(height: BuSpace.xl),
        const BuHeroCard(eyebrow: 'Coming soon', title: 'Your Inbox is on its way', subtitle: 'Chat with your table, your friends and the venue, all in one place. Nothing here saves or sends anything yet.', trailing: Icon(Ionicons.chatbubble_ellipses, size: 38, color: Color(0xFFFF8A33))),
        const SizedBox(height: BuSpace.xl),
        const BuSectionHeader(eyebrow: 'What it will hold', title: 'In your Inbox'),
        const SizedBox(height: BuSpace.m),
        const BuListCard(
          children: [
            BuListRow(title: 'Messages', subtitle: 'Friends, venues and hosts', icon: Ionicons.chatbubble_outline, trailing: BuComingSoonPill(), showChevron: false),
            BuListRow(title: 'Group chats', subtitle: 'The people at your table, for the night', icon: Ionicons.people_outline, trailing: BuComingSoonPill(), showChevron: false),
            BuListRow(title: 'Requests', subtitle: 'People who want to message you', icon: Ionicons.mail_unread_outline, trailing: BuComingSoonPill(), showChevron: false),
            BuListRow(title: 'Support', subtitle: 'Help with a booking, from BottlesUp', icon: Ionicons.help_buoy_outline, trailing: BuComingSoonPill(), showChevron: false),
          ],
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.label, this.selected);

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: selected ? bu.ink : bu.line, width: selected ? 2 : 1))),
      child: Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: selected ? bu.ink : bu.muted, fontSize: 15)),
    );
  }
}
