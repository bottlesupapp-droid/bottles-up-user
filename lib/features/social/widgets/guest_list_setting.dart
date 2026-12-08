import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';

/// "Show me on guest lists", for a person's own profile. Off until they turn it on.
class GuestListSetting extends ConsumerStatefulWidget {
  const GuestListSetting({super.key, required this.actor});

  final String actor;

  @override
  ConsumerState<GuestListSetting> createState() => _GuestListSettingState();
}

class _GuestListSettingState extends ConsumerState<GuestListSetting> {
  bool _busy = false;

  Future<void> _set(bool show) async {
    setState(() => _busy = true);
    try {
      await ref.read(eventPeopleServiceProvider).setShownOnGuestLists(actor: widget.actor, show: show);
      ref.invalidate(onGuestListsProvider(widget.actor));
      await ref.read(onGuestListsProvider(widget.actor).future);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is SiteException ? e.message : actionFailedMessage)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const title = Text('Show me on guest lists');
    return ref.watch(onGuestListsProvider(widget.actor)).when(
          loading: () => const ListTile(title: title, trailing: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          error: (e, _) => ListTile(
            key: const Key('guest-lists-failed'),
            title: title,
            subtitle: Text(e is SiteException ? e.message : loadFailedMessage('your guest list setting')),
            trailing: const Icon(Icons.refresh),
            onTap: () => ref.invalidate(onGuestListsProvider(widget.actor)),
          ),
          data: (show) => SwitchListTile(
            key: const Key('guest-lists'),
            value: show,
            onChanged: _busy ? null : _set,
            title: title,
            subtitle: const Text('Where an event shows who is going, other ticket holders can see you.'),
          ),
        );
  }
}
