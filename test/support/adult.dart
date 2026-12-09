import 'package:bottles_up_user/core/age/age_signal.dart';
import 'package:bottles_up_user/core/age/social_age.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The social side open to the person, as it is once their phone has said they are 18 or over. Tests of the social screens start here; the
/// check itself is tested in age_check_test.dart.
class _KnownAdult extends SocialAge {
  _KnownAdult() : super(const AgeSignal(), const AgeMemory(), null) {
    state = const SocialAgeState(confirmed: true);
  }
}

final Override adultForSocial = socialAgeProvider.overrideWith((ref) => _KnownAdult());
