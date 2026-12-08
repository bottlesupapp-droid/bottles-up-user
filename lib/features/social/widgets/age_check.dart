import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/age/age_signal.dart';
import '../../../core/age/social_age.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../site/providers/site_providers.dart';

/// Why the social side stays closed, in words.
String ageAnswerMessage(AgeAnswer answer) => switch (answer) {
      AgeAnswer.underage => 'Social is only for people 18 and over.',
      AgeAnswer.notShared => 'Your age was not shared, so social stays closed. You can allow sharing in your phone settings and try again.',
      AgeAnswer.unavailable => 'Your phone could not share an age range. An iPhone needs iOS 26 or later; an Android phone needs an up-to-date Google Play.',
      AgeAnswer.failed => 'We could not check just now. Try again.',
      AgeAnswer.adult => '',
    };

/// Asks to check the person's age before the social side opens.
class AgeCheckCard extends ConsumerWidget {
  const AgeCheckCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final age = ref.watch(socialAgeProvider);
    // Not known yet: someone already found old enough must not see the question flash by.
    if (age.restoring) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final answer = age.answer;
    return BuCard(
      key: const Key('age-card'),
      padding: const EdgeInsets.all(BuSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Social is for 18 and over', style: theme.textTheme.titleMedium),
          const SizedBox(height: BuSpace.s),
          Text('Your phone can tell BottlesUp whether you are 18 or over. Your birth date is not shared, and booking works either way.', style: theme.textTheme.bodyMedium),
          if (answer != null && answer != AgeAnswer.adult) ...[
            const SizedBox(height: BuSpace.s),
            Text(ageAnswerMessage(answer), key: const Key('age-answer'), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: BuSpace.m),
          FilledButton(
            key: const Key('age-check'),
            onPressed: age.asking ? null : () => ref.read(socialAgeProvider.notifier).ask(),
            child: Text(age.asking ? 'Checking...' : 'Check my age'),
          ),
        ],
      ),
    );
  }
}

/// A whole page asking for the check, where a social screen would be.
class AgeCheckPage extends StatelessWidget {
  const AgeCheckPage({super.key, this.title = 'Social'});

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const SingleChildScrollView(padding: EdgeInsets.all(BuSpace.page), child: AgeCheckCard()),
      );
}

/// For a social page that has no gate of its own: [child] only for someone found old enough, while social is switched on.
class SocialAgeGate extends ConsumerWidget {
  const SocialAgeGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until the switches are known the page is not built, or it would read social things before anyone had said they may be shown.
    final features = ref.watch(featuresProvider);
    if (!features.hasValue && !features.hasError) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return ref.watch(socialAgeLockedProvider) ? const AgeCheckPage() : child;
  }
}
