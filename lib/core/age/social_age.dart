import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../site/providers/site_providers.dart';
import 'age_signal.dart';

/// The youngest a person can be to use the social side. Booking tickets and tables has its own rules and does not ask.
const int socialMinimumAge = 18;

class SocialAgeState {
  const SocialAgeState({this.confirmed = false, this.restoring = false, this.asking = false, this.answer});

  /// The social side is open to this person.
  final bool confirmed;

  /// Still reading what was remembered; nothing is known yet.
  final bool restoring;
  final bool asking;

  /// The last answer, for saying why it stays closed.
  final AgeAnswer? answer;
}

/// Whether the signed-in person may use the social side. The phone is asked when they choose to open it, and again at each start for someone
/// who was found old enough before.
class SocialAge extends StateNotifier<SocialAgeState> {
  SocialAge(this._signal, this._memory, this._user) : super(SocialAgeState(restoring: _user != null)) {
    _restore();
  }

  final AgeSignal _signal;
  final AgeMemory _memory;
  final String? _user;

  Future<void> _restore() async {
    final user = _user;
    if (user == null) return;
    final before = await _memory.confirmed(user);
    if (!mounted || !state.restoring) return;
    if (!before) {
      state = const SocialAgeState();
      return;
    }
    // As last time while the phone is asked again.
    state = const SocialAgeState(confirmed: true);
    final answer = await _signal.ask(socialMinimumAge);
    if (!mounted) return;
    // Only a real "no" closes it again: a phone that cannot answer just now does not undo an earlier "yes".
    if (answer == AgeAnswer.underage || answer == AgeAnswer.notShared) {
      state = SocialAgeState(answer: answer);
      await _memory.remember(user, false);
    }
  }

  /// The person asked to open the social side.
  Future<void> ask() async {
    if (state.asking) return;
    state = const SocialAgeState(asking: true);
    final answer = await _signal.ask(socialMinimumAge);
    if (!mounted) return;
    final yes = answer == AgeAnswer.adult;
    state = SocialAgeState(confirmed: yes, answer: answer);
    final user = _user;
    if (user != null) await _memory.remember(user, yes);
  }
}

final ageSignalProvider = Provider<AgeSignal>((ref) => const AgeSignal());
final ageMemoryProvider = Provider<AgeMemory>((ref) => const AgeMemory());

/// Made again when someone signs in or out, so one person's answer is never used for another.
final socialAgeProvider = StateNotifierProvider<SocialAge, SocialAgeState>((ref) {
  final auth = ref.watch(siteClientProvider).auth;
  final user = auth.currentUser?.id;
  final changes = auth.onAuthStateChange.listen((change) {
    if (change.session?.user.id != user) ref.invalidateSelf();
  }, onError: (_) {});
  ref.onDispose(changes.cancel);
  return SocialAge(ref.watch(ageSignalProvider), ref.watch(ageMemoryProvider), user);
});
