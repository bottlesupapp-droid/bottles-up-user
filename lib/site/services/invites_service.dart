import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/invite.dart';
import '../site_error.dart';

/// Invitations to events between friends, and who to follow.
class InvitesService {
  InvitesService(this._db);

  final SupabaseClient _db;

  Future<Object?> _rpc(String name, Map<String, dynamic> params, String generic) async {
    try {
      return await _db.rpc(name, params: params);
    } catch (error) {
      throw siteExceptionFromRpc(error, generic: generic);
    }
  }

  Future<List<SuggestedProfile>> suggestions(String actor, {int limit = 10}) async =>
      parseSuggestions(await _rpc('profile_suggestions', {'p_actor': actor, 'p_limit': limit}, loadFailedMessage('suggestions')));

  /// The people who follow [actor], with who is already invited to [eventId].
  Future<List<InviteFriend>> friends({required String actor, required String eventId}) async =>
      parseInviteFriends(await _rpc('event_invite_friends', {'p_actor': actor, 'p_event': eventId}, loadFailedMessage('your followers')));

  /// How many invitations went out.
  Future<int> send({required String actor, required String eventId, required List<String> to}) async {
    final answer = await _rpc('event_invite_send', {'p_actor': actor, 'p_event': eventId, 'p_to': to}, actionFailedMessage);
    return answer is Map && answer['sent'] is num ? (answer['sent'] as num).toInt() : 0;
  }

  Future<List<EventInvite>> mine(String actor) async => parseEventInvites(await _rpc('event_invites_mine', {'p_actor': actor}, loadFailedMessage('your invitations')));

  Future<void> decline({required String actor, required String inviteId}) async {
    await _rpc('event_invite_decline', {'p_actor': actor, 'p_invite': inviteId}, actionFailedMessage);
  }
}
