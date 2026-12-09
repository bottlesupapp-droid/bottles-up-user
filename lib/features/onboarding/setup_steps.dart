import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/age/social_age.dart';
import '../../site/models/features.dart';
import '../../site/providers/site_providers.dart';

const String setupStepsPath = '/welcome';

/// The mark kept on the account once its owner has been through the steps (or skipped them).
const String setupDoneKey = 'setup_steps_done';

/// How long after an account is made it still counts as new. Accounts that were already there never see the steps.
const Duration newAccountFor = Duration(hours: 24);

/// Whether an account is new enough, and not yet through the steps.
bool accountNeedsSetup({required String? createdAt, required Map<String, dynamic>? metadata, required DateTime now}) {
  if (metadata?[setupDoneKey] == true) return false;
  final made = DateTime.tryParse(createdAt ?? '');
  return made != null && now.difference(made) < newAccountFor;
}

/// Who still has the steps to see. Also remembers who has been through them on this phone, so the steps never come back if saving the mark on the account failed.
class SetupSteps {
  final Set<String> _seen = {};

  bool due(User? user) => user != null && !_seen.contains(user.id) && accountNeedsSetup(createdAt: user.createdAt, metadata: user.userMetadata, now: clock.now());

  void markSeen(String userId) => _seen.add(userId);
}

final setupSteps = SetupSteps();

final setupStepsProvider = Provider<SetupSteps>((ref) => setupSteps);

/// A new account is taken through the steps when it first reaches the home screen. A link to anywhere else is opened as asked.
String? setupStepsRedirect({required Uri uri, required bool due}) => due && uri.path == '/home' ? setupStepsPath : null;

/// Whether the interests and privacy steps belong to the walkthrough: true once the social side is open to this person (BottlesUp has switched it on and their phone has said they are 18
/// or over), false once it is known it is not, and null while that is still being found out (the switches are being read, or the remembered age answer is). Watching it is what starts
/// reading the switches. The screen keeps the first real answer, so a step is never shown and then taken away.
final setupWithSocialProvider = Provider<bool?>((ref) {
  final features = ref.watch(featuresProvider);
  if (!features.hasValue && !features.hasError) return null;
  // Only looked at while social is switched on, so with it off the age check is never started from here.
  if (ref.watch(socialSwitchedOnProvider)) {
    final age = ref.watch(socialAgeProvider);
    if (age.restoring || age.asking) return null;
  }
  return ref.watch(featureOnProvider(Feature.social));
});
