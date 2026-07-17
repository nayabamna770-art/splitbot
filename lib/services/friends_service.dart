import 'dart:async';
import 'dart:isolate';

import '../models/models.dart';
import 'api_service.dart';
import 'supabase_service.dart';
import 'user_service.dart';

/// Friend-request system (owner's explicit ask: mimic Splitwise's model —
/// no open/UUID-based group joining; you add people you're actually
/// friends with). Backed by `public.friend_requests`
/// (backend/migrations/004_friends.sql), gone straight to Supabase since
/// there's no computation involved, same as GroupsService.
abstract final class FriendsService {
  static const _bothSidesSelect =
      '*, requester:users!friend_requests_requester_id_fkey(*), '
      'addressee:users!friend_requests_addressee_id_fkey(*)';

  static Future<List<Map<String, dynamic>>> _myRequestRows() async {
    final rows = await SupabaseService.client
        .from('friend_requests')
        .select(_bothSidesSelect);
    return (rows as List).cast<Map<String, dynamic>>();
  }

  static FriendRequest _toFriendRequest(Map<String, dynamic> row, String myId) {
    final otherKey = row['requester_id'] == myId ? 'addressee' : 'requester';
    return FriendRequest.fromJson(row, otherUserKey: otherKey);
  }

  /// Accepted friends.
  static Future<List<FriendRequest>> friends() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return [];
    final rows = await _myRequestRows();
    if (rows.length > 100) {
      return await Isolate.run(() {
        return rows
            .where((r) => r['status'] == 'accepted')
            .map((r) => _toFriendRequest(r, myId))
            .toList();
      });
    }
    return rows
        .where((r) => r['status'] == 'accepted')
        .map((r) => _toFriendRequest(r, myId))
        .toList();
  }

  /// Requests someone else sent you, awaiting your response.
  static Future<List<FriendRequest>> incomingRequests() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return [];
    final rows = await _myRequestRows();
    if (rows.length > 100) {
      return await Isolate.run(() {
        return rows
            .where((r) => r['status'] == 'pending' && r['addressee_id'] == myId)
            .map((r) => _toFriendRequest(r, myId))
            .toList();
      });
    }
    return rows
        .where((r) => r['status'] == 'pending' && r['addressee_id'] == myId)
        .map((r) => _toFriendRequest(r, myId))
        .toList();
  }

  /// Requests you sent, awaiting their response.
  static Future<List<FriendRequest>> outgoingRequests() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return [];
    final rows = await _myRequestRows();
    if (rows.length > 100) {
      return await Isolate.run(() {
        return rows
            .where((r) => r['status'] == 'pending' && r['requester_id'] == myId)
            .map((r) => _toFriendRequest(r, myId))
            .toList();
      });
    }
    return rows
        .where((r) => r['status'] == 'pending' && r['requester_id'] == myId)
        .map((r) => _toFriendRequest(r, myId))
        .toList();
  }

  /// Search by email or WhatsApp phone (exact-ish substring match) — the
  /// discovery step before sending a request. Excludes yourself.
  static Future<List<AppUser>> searchUsers(String query) async {
    final myId = await UserService.currentPublicUserId();
    final q = query.trim();
    if (q.isEmpty) return [];
    // Supabase's filter-string parser uses `*` as the ILIKE wildcard, not a
    // literal `%` — verified working via a live device test.
    final rows = await SupabaseService.client
        .from('users')
        .select()
        .or('email.ilike.*$q*,whatsapp_phone.ilike.*$q*')
        .limit(20);
    return rows
        .cast<Map<String, dynamic>>()
        .map(AppUser.fromJson)
        .where((u) => u.id != myId)
        .toList();
  }

  /// Sends a friend request. If the other person already sent YOU one
  /// (mutual add), accepts theirs instead of creating a duplicate —
  /// matches how every friend-request UX handles the crossed-wires case.
  static Future<void> sendRequest(String otherUserId) async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) throw StateError('Not signed in.');

    final reverse = await SupabaseService.client
        .from('friend_requests')
        .select('id, status')
        .eq('requester_id', otherUserId)
        .eq('addressee_id', myId)
        .maybeSingle();

    if (reverse != null && reverse['status'] == 'pending') {
      await acceptRequest(reverse['id'] as String);
      return;
    }

    final insertRes = await SupabaseService.client.from('friend_requests').insert({
      'requester_id': myId,
      'addressee_id': otherUserId,
    }).select('id').single();

    final requestId = insertRes['id'] as String;

    unawaited(
      ApiService.notifyFriendRequest(
        requesterId: myId,
        addresseeId: otherUserId,
        event: 'sent',
        requestId: requestId,
      ).catchError((_) {}),
    );
  }

  static Future<void> acceptRequest(String requestId) async {
    final row = await SupabaseService.client
        .from('friend_requests')
        .select('requester_id, addressee_id')
        .eq('id', requestId)
        .single();
    await SupabaseService.client
        .from('friend_requests')
        .update({'status': 'accepted'})
        .eq('id', requestId);
    unawaited(
      ApiService.notifyFriendRequest(
        requesterId: row['requester_id'] as String,
        addresseeId: row['addressee_id'] as String,
        event: 'accepted',
        requestId: requestId,
      ).catchError((_) {}),
    );
  }

  static Future<void> declineRequest(String requestId) => SupabaseService.client
      .from('friend_requests')
      .update({'status': 'declined'})
      .eq('id', requestId);

  /// Cancels a request you sent, or removes an accepted friendship
  /// (unfriend) — same delete policy covers both.
  static Future<void> removeOrCancel(String requestId) => SupabaseService.client
      .from('friend_requests')
      .delete()
      .eq('id', requestId);
}
