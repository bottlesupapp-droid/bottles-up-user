import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/site_widgets.dart';
import '../../../site/models/features.dart';
import '../../../site/models/invite.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/profile_rules.dart';
import '../../../site/site_error.dart';

/// A round picture from an address, or initials.
class InviteFace extends StatelessWidget {
  const InviteFace({super.key, required this.name, this.url, this.size = 36});

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (url != null) return SizedBox(width: size, height: size, child: ClipOval(child: NetworkPicture(url: url, width: size, height: size, radius: size / 2)));
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
      child: Text(initialsOf(name), style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w800, color: theme.colorScheme.onPrimaryContainer)),
    );
  }
}

/// Says no to an invitation and reads the list again.
Future<void> declineInvite(BuildContext context, WidgetRef ref, EventInvite invite) async {
  final actor = ref.read(actorProfileProvider);
  if (actor == null) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(invitesServiceProvider).decline(actor: actor.id, inviteId: invite.id);
    ref.invalidate(myInvitesProvider);
  } on SiteException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// On an event page: who invited you to it, and inviting your own friends. Only for a person's own profile, while social is on and the event is not over.
class EventInviteSection extends ConsumerWidget {
  const EventInviteSection({super.key, required this.eventId, required this.over});

  final String eventId;
  final bool over;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (over || !ref.watch(featureOnProvider(Feature.social))) return const SizedBox.shrink();
    final actor = ref.watch(actorProfileProvider);
    if (actor == null || actor.isBusiness) return const SizedBox.shrink();
    final waiting = [for (final i in ref.watch(myInvitesProvider).valueOrNull ?? const <EventInvite>[]) if (i.eventId == eventId && i.pending) i];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (waiting.isNotEmpty)
        Container(
          key: const Key('invite-banner'),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(BuRadius.tile)),
          child: Row(children: [
            InviteFace(name: waiting.first.fromName, url: waiting.first.fromAvatarUrl),
            const SizedBox(width: 10),
            Expanded(child: Text(waiting.length == 1 ? '${waiting.first.fromName} invited you' : '${waiting.first.fromName} and ${waiting.length - 1} more invited you')),
            TextButton(
              key: const Key('invite-decline'),
              onPressed: () async {
                for (final i in waiting) {
                  await declineInvite(context, ref, i);
                }
              },
              child: const Text('Not going'),
            ),
          ]),
        ),
      TextButton.icon(
        key: const Key('invite-friends'),
        onPressed: () => showInviteFriends(context, actorId: actor.id, eventId: eventId),
        icon: const Icon(Icons.person_add_alt, size: 18),
        label: const Text('Invite friends'),
      ),
    ]);
  }
}

/// The list of followers to invite.
Future<void> showInviteFriends(BuildContext context, {required String actorId, required String eventId}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _InviteSheet(actorId: actorId, eventId: eventId),
    );

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.actorId, required this.eventId});

  final String actorId;
  final String eventId;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  /// The most the website takes at once.
  static const _atOnce = 30;

  List<InviteFriend>? _friends;
  final Set<String> _chosen = {};
  String? _problem;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _problem = null);
    try {
      final friends = await ref.read(invitesServiceProvider).friends(actor: widget.actorId, eventId: widget.eventId);
      if (mounted) setState(() => _friends = friends);
    } on SiteException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _problem = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final sent = await ref.read(invitesServiceProvider).send(actor: widget.actorId, eventId: widget.eventId, to: _chosen.toList());
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(sent == 1 ? '1 invitation sent.' : '$sent invitations sent.')));
    } on SiteException catch (e) {
      if (mounted) {
        setState(() {
          _problem = e.message;
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final friends = _friends;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Invite friends', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text('People who follow you. An invitation is not a ticket.', style: theme.textTheme.bodySmall, textAlign: TextAlign.center)),
          const SizedBox(height: 8),
          if (friends == null && _problem == null) const Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()),
          if (friends != null && friends.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('Only people who follow you can be invited. Nobody follows you yet.', key: Key('invite-nobody'), textAlign: TextAlign.center)),
          if (friends != null && friends.isNotEmpty)
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final f in friends)
                  CheckboxListTile(
                    key: Key('invite-${f.handle}'),
                    value: f.invited || _chosen.contains(f.id),
                    onChanged: f.invited || _sending || (!_chosen.contains(f.id) && _chosen.length >= _atOnce)
                        ? null
                        : (on) => setState(() => on == true ? _chosen.add(f.id) : _chosen.remove(f.id)),
                    secondary: InviteFace(name: f.name, url: f.avatarUrl),
                    title: Text(f.name),
                    subtitle: Text(f.invited ? 'Invited' : '@${f.handle}'),
                  ),
              ]),
            ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Column(children: [
                Text(_problem!, key: const Key('invite-problem'), style: TextStyle(color: theme.colorScheme.error), textAlign: TextAlign.center),
                if (friends == null) TextButton(onPressed: _load, child: const Text('Try again')),
              ]),
            ),
          if (friends != null && friends.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('invite-send'),
                  onPressed: _chosen.isEmpty || _sending ? null : _send,
                  child: Text(_sending ? 'Sending...' : (_chosen.length <= 1 ? 'Send invitation' : 'Send ${_chosen.length} invitations')),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
