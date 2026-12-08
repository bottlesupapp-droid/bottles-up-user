import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../site/providers/site_providers.dart';
import '../../../site/site_config.dart';
import '../../../site/when.dart';

/// The address of a private event, or when it will appear. Draws nothing for an ordinary event or one that is over.
class PrivateAddress extends ConsumerWidget {
  const PrivateAddress({super.key, required this.eventId, this.heading});

  final String eventId;

  /// A title above it, where the page has titled sections.
  final String? heading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(eventPlaceProvider(eventId)).valueOrNull;
    if (place == null || !place.isPrivate || place.over) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final address = place.address;
    final line = address ??
        (!place.hasTicket
            ? 'Ticket holders get the address before the event.'
            : place.showsAt == null
                ? 'The address appears here before the event.'
                : 'The address appears here from ${formatWhen(place.showsAt!)}.');
    return Padding(
      key: const Key('private-address'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading != null) ...[
            Text(heading!, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(address == null ? Icons.lock_outline : Icons.lock_open_outlined, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(line, key: const Key('private-address-line'), style: theme.textTheme.bodyMedium)),
            ],
          ),
          if (address != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('private-directions'),
              onPressed: () => ref.read(urlOpenerProvider)(mapsSearchUri(address)),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Directions'),
            ),
          ],
        ],
      ),
    );
  }
}
