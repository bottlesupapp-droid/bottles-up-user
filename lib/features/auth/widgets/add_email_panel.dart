import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';
import '../../profile/logic/profile_completion.dart';

/// For an account that signed in with a phone number, where an e-mail address is needed (buying, and seeing what was bought): type one, open the link sent to it, come back.
/// When it is confirmed the screen around this carries on by itself.
class AddEmailPanel extends ConsumerStatefulWidget {
  const AddEmailPanel({super.key, required this.why});

  /// Why an address is needed here, in a sentence.
  final String why;

  @override
  ConsumerState<AddEmailPanel> createState() => _AddEmailPanelState();
}

class _AddEmailPanelState extends ConsumerState<AddEmailPanel> {
  final _email = TextEditingController();
  String? _sentTo;
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // A link already on its way (the app may have been closed while the person looked for it).
    _sentTo = ref.read(accountEmailServiceProvider).waitingFor;
    _suggest();
  }

  /// The address the person gave when completing their profile, so they need not type it twice.
  Future<void> _suggest() async {
    try {
      final details = await ref.read(profileCompletionServiceProvider).load();
      final known = details.email?.trim() ?? '';
      if (mounted && _email.text.isEmpty && known.isNotEmpty) _email.text = known;
    } catch (_) {
      // Nothing to suggest: the person types it.
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  /// Runs one request at a time, and shows what went wrong.
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await work();
    } on SiteException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(String address) => _run(() async {
        await ref.read(accountEmailServiceProvider).request(address);
        if (mounted) setState(() => _sentTo = address);
      });

  void _sendTyped() {
    final problem = emailProblem(_email.text);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    _send(_email.text.trim());
  }

  Future<void> _check() => _run(() async {
        final done = await ref.read(accountEmailServiceProvider).confirmed();
        if (!mounted) return;
        if (!done) {
          setState(() => _problem = 'That address is not confirmed yet. Open the link in the e-mail, then try again.');
          return;
        }
        ref.invalidate(needsAccountEmailProvider);
        ref.invalidate(accountProvider);
        ref.invalidate(myTicketOrdersProvider);
        ref.invalidate(myTableBookingsProvider);
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sent = _sentTo;
    return SingleChildScrollView(
      key: const Key('add-email'),
      // Room at the bottom for the tab bar when this is inside a tab.
      padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.xl, BuSpace.page, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: BuIconTile(icon: Icons.mail_outline, size: 52)),
          const SizedBox(height: BuSpace.l),
          Text(sent == null ? 'Add your e-mail' : 'Check your inbox', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
          const SizedBox(height: BuSpace.s),
          Text(sent == null ? widget.why : 'We sent a link to $sent. Open it, then come back here.', key: const Key('add-email-text'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          const SizedBox(height: BuSpace.xl),
          if (sent == null)
            TextField(
              key: const Key('add-email-field'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendTyped(),
              decoration: const InputDecoration(labelText: 'E-mail address'),
            ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: BuSpace.s),
              child: Text(_problem!, key: const Key('add-email-problem'), textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
            ),
          const SizedBox(height: BuSpace.l),
          if (sent == null)
            FilledButton(key: const Key('add-email-send'), onPressed: _busy ? null : _sendTyped, child: const Text('Send me a link'))
          else ...[
            FilledButton(key: const Key('add-email-check'), onPressed: _busy ? null : _check, child: const Text('I have opened the link')),
            TextButton(key: const Key('add-email-again'), onPressed: _busy ? null : () => _send(sent), child: const Text('Send it again')),
            TextButton(
              key: const Key('add-email-change'),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _sentTo = null;
                        _problem = null;
                        _email.text = sent;
                      }),
              child: const Text('Use a different address'),
            ),
          ],
        ],
      ),
    );
  }
}
