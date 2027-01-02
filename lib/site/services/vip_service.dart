import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vip.dart';
import '../site_error.dart';

/// The signed-in person's VIP memberships, matched by the website on their confirmed e-mail address.
class VipService {
  VipService(this._db);

  final SupabaseClient _db;

  Future<List<VipMembership>> mine() async {
    try {
      return parseVipMemberships(await _db.rpc('vip_mine', params: const <String, dynamic>{}));
    } catch (error) {
      throw siteExceptionFromRpc(error, generic: loadFailedMessage('your VIP perks'));
    }
  }
}
