import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../site/models/ticket_order.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';

/// Asking for a ticket's money back, and what became of the request. BottlesUp decides each one; asking cancels nothing.
class TicketRefundSection extends ConsumerWidget {
  const TicketRefundSection({super.key, required this.order});

  final TicketOrder order;

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context);
    // While the request is on its way neither the back button nor a tap outside closes it (see [_AskDialog]): a request that went off must still be seen to have gone.
    await showDialog<bool>(context: context, builder: (_) => _AskDialog(orderId: order.id));
    // However it closed (sent, cancelled, or "you have already asked"), ask the website again where the request stands, so the page never offers a button for a request that exists.
    container.invalidate(ticketRefundProvider(order.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refund = ref.watch(ticketRefundProvider(order.id)).valueOrNull;
    if (refund == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    Widget answer(String key, String title, String text) => Container(
          key: Key(key),
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(text),
            if (refund.note != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('From BottlesUp: ${refund.note}', key: const Key('refund-note'))),
          ]),
        );

    return switch (refund.status) {
      'requested' => answer('refund-requested', 'Refund requested', 'The BottlesUp team will look at it. Your ticket still works until they answer.'),
      'declined' => answer('refund-declined', 'Refund declined', 'Your ticket still works.'),
      'refunded' => answer('refund-done', 'Refunded', 'The money goes back to the card you paid with. Your bank can take a few days to show it.'),
      _ => refund.canAsk && order.isPaid
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(alignment: Alignment.centerLeft, child: TextButton(key: const Key('ask-refund'), onPressed: () => _ask(context, ref), child: const Text('Request a refund'))),
            )
          : const SizedBox.shrink(),
    };
  }
}

class _AskDialog extends ConsumerStatefulWidget {
  const _AskDialog({required this.orderId});

  final String orderId;

  @override
  ConsumerState<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends ConsumerState<_AskDialog> {
  final _reason = TextEditingController();
  bool _sending = false;
  String? _problem;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_reason.text.trim().length < 3) {
      setState(() => _problem = 'Tell us why in a few words.');
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      await ref.read(myTicketsServiceProvider).requestRefund(widget.orderId, _reason.text);
      if (mounted) Navigator.of(context).pop(true);
    } on SiteException catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _problem = e.message;
        });
      }
    } catch (_) {
      // Whatever else went wrong, the dialog must never be left stuck on "Sending...", which the back button now respects.
      if (mounted) {
        setState(() {
          _sending = false;
          _problem = 'We could not send your request. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // While the request is on its way the back button does nothing; the answer closes the dialog.
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: const Text('Request a refund'),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('The BottlesUp team decides each request. Asking does not cancel your ticket.'),
          const SizedBox(height: 12),
          TextField(key: const Key('refund-reason'), controller: _reason, enabled: !_sending, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'Why?', border: OutlineInputBorder())),
          if (_problem != null) Text(_problem!, key: const Key('refund-problem'), style: TextStyle(color: theme.colorScheme.error)),
        ]),
        actions: [
          TextButton(onPressed: _sending ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(key: const Key('send-refund-request'), onPressed: _sending ? null : _send, child: Text(_sending ? 'Sending...' : 'Send request')),
        ],
      ),
    );
  }
}
