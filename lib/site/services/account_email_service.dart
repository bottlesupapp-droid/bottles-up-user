import 'package:supabase_flutter/supabase_flutter.dart';

import '../site_error.dart';

/// Giving a phone-only account an e-mail address. Supabase sends a link to it, and the address is the account's only once that link is opened: that is what lets the
/// database show the person the tickets and bookings made with it. ("Confirm email" must stay on in Supabase for that to be true.)
class AccountEmailService {
  AccountEmailService(this._db);

  final SupabaseClient _db;

  /// The address that has been sent a link and not been confirmed yet; null when there is none.
  String? get waitingFor {
    final address = _db.auth.currentUser?.newEmail?.trim() ?? '';
    return address.isEmpty ? null : address;
  }

  /// Sends the link to [email].
  Future<void> request(String email) async {
    try {
      await _db.auth.updateUser(UserAttributes(email: email.trim()));
    } catch (error) {
      logProblem('add an e-mail', error);
      throw SiteException(_sentence(error));
    }
  }

  /// Reads the account again, with a new sign-in token that carries the address. True once it is confirmed.
  Future<bool> confirmed() async {
    try {
      final response = await _db.auth.refreshSession();
      return (response.user?.email ?? '').isNotEmpty;
    } catch (error) {
      logProblem('check the e-mail', error);
      throw const SiteException('We could not check yet. Check your connection and try again.');
    }
  }

  String _sentence(Object error) {
    if (error is AuthException) {
      if (error.code == 'email_exists' || error.message.toLowerCase().contains('already been registered')) {
        return 'That e-mail already has a BottlesUp account. Use another address, or sign out and sign in with that one.';
      }
      if (error.statusCode == '429' || error.code == 'over_email_send_rate_limit') return 'Please wait a minute before asking for another e-mail.';
      if (error.code == 'email_address_invalid') return 'That e-mail address was not accepted. Check it and try again.';
    }
    return 'We could not send the e-mail. Check your connection and try again.';
  }
}
