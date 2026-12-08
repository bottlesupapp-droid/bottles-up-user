import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the phone said when asked whether the person is old enough.
enum AgeAnswer { adult, underage, notShared, unavailable, failed }

/// Asks the phone: iOS (Declared Age Range, iOS 26 and later) or Google Play (Play Age Signals). Only the answer to "this old or older?" comes
/// back: no age and no birth date. The native side is in `ios/Runner/AppDelegate.swift` and `android/.../MainActivity.kt`.
class AgeSignal {
  const AgeSignal();

  static const MethodChannel channel = MethodChannel('com.btlup.pop/age_signal');

  Future<AgeAnswer> ask(int minimumAge) async {
    try {
      return switch (await channel.invokeMethod<String>('ask', {'minimumAge': minimumAge})) {
        'adult' => AgeAnswer.adult,
        'underage' => AgeAnswer.underage,
        'notShared' => AgeAnswer.notShared,
        'unavailable' => AgeAnswer.unavailable,
        _ => AgeAnswer.failed,
      };
    } on MissingPluginException {
      return AgeAnswer.unavailable;
    } catch (_) {
      return AgeAnswer.failed;
    }
  }
}

/// Remembers, on this phone only, that an account was found old enough. Nothing else about age is kept, and nothing is sent anywhere.
class AgeMemory {
  const AgeMemory();

  static String _key(String user) => 'social_age_ok_$user';

  Future<bool> confirmed(String user) async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key(user)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> remember(String user, bool oldEnough) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      oldEnough ? await prefs.setBool(_key(user), true) : await prefs.remove(_key(user));
    } catch (_) {
      // Not remembered: the person is simply asked again next time.
    }
  }
}
