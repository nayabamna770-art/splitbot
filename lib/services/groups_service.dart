import 'package:uuid/uuid.dart';

import '../core/api_logger.dart';
import '../models/models.dart';
import 'supabase_service.dart';
import 'user_service.dart';

const _uuid = Uuid();

/// Groups/members access — goes straight to Supabase via PostgREST + RLS,
/// NOT the backend API. There's no computation involved (unlike expenses),
/// so there's nothing for the backend to own here (root ARCHITECTURE.md §2).
abstract final class GroupsService {
  /// Groups the signed-in user belongs to.
  static Future<List<Group>> myGroups() async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) return [];
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT groups',
      table: 'group_memberships',
      call: () async {
        final rows = await SupabaseService.client
            .from('group_memberships')
            .select('groups(*)')
            .eq('user_id', userId);
        return (rows as List)
            .map(
              (r) => Group.fromJson(
                (r as Map<String, dynamic>)['groups'] as Map<String, dynamic>,
              ),
            )
            .toList();
      },
    );
  }

  /// Creates a group, adds the caller as its first member, and adds the
  /// given friends too (Splitwise-style: you pick who's in the group from
  /// people you're already friends with — no open/UUID-based joining, see
  /// backend/migrations/004_friends.sql). Every id in [friendUserIds] must
  /// be an accepted friend of the caller or the membership insert is
  /// rejected by RLS.
  ///
  /// The group id is generated client-side rather than left to the DB
  /// default and read back via `.select()` — RLS's `groups_select` policy
  /// requires group membership to see a row, but membership doesn't exist
  /// until the membership insert below, so a chained `insert().select()`
  /// (implicit `RETURNING`, itself subject to the SELECT policy) fails with
  /// "new row violates row-level security policy" even though the INSERT
  /// itself is allowed. Knowing the id upfront sidesteps the ordering
  /// problem entirely — confirmed via a live RLS repro against the project.
  static Future<Group> createGroup(
    String name, {
    List<String> friendUserIds = const [],
  }) async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) {
      throw StateError('Not signed in.');
    }
    final id = _uuid.v4();
    await SupabaseService.client.from('groups').insert({
      'id': id,
      'group_name': name,
      'created_by': userId,
    });
    await SupabaseService.client.from('group_memberships').insert({
      'group_id': id,
      'user_id': userId,
    });
    for (final friendId in friendUserIds) {
      await SupabaseService.client.from('group_memberships').insert({
        'group_id': id,
        'user_id': friendId,
      });
    }
    return Group(id: id, groupName: name, currency: 'PKR', createdBy: userId);
  }

  /// Finds (or creates) the hidden 1:1 "direct" group shared with
  /// [friendUserId] — Splitwise's non-group friend-to-friend expenses (see
  /// backend/migrations/009_direct_groups.sql). Reused on every subsequent
  /// call for the same pair, so all direct expenses between two friends
  /// land in the same place.
  static Future<Group> getOrCreateDirectGroup(String friendUserId) async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) throw StateError('Not signed in.');

    final myDirectRows =
        (await SupabaseService.client
                .from('group_memberships')
                .select('group_id, groups!inner(*)')
                .eq('user_id', userId)
                .eq('groups.is_direct', true))
            .cast<Map<String, dynamic>>();
    final myDirectGroupIds = myDirectRows
        .map((r) => r['group_id'] as String)
        .toList();

    if (myDirectGroupIds.isNotEmpty) {
      final sharedRows =
          (await SupabaseService.client
                  .from('group_memberships')
                  .select('group_id')
                  .eq('user_id', friendUserId)
                  .inFilter('group_id', myDirectGroupIds))
              .cast<Map<String, dynamic>>();
      final sharedIds = sharedRows.map((r) => r['group_id'] as String).toSet();
      if (sharedIds.isNotEmpty) {
        final match = myDirectRows.firstWhere(
          (r) => sharedIds.contains(r['group_id']),
        );
        return Group.fromJson(match['groups'] as Map<String, dynamic>);
      }
    }

    final id = _uuid.v4();
    await SupabaseService.client.from('groups').insert({
      'id': id,
      'group_name': 'Direct',
      'created_by': userId,
      'is_direct': true,
    });
    await SupabaseService.client.from('group_memberships').insert({
      'group_id': id,
      'user_id': userId,
    });
    await SupabaseService.client.from('group_memberships').insert({
      'group_id': id,
      'user_id': friendUserId,
    });
    return Group(
      id: id,
      groupName: 'Direct',
      currency: 'PKR',
      createdBy: userId,
      isDirect: true,
    );
  }

  /// Adds a friend to an existing group (RLS requires an accepted
  /// friendship — see 004_friends.sql).
  static Future<void> addMember(String groupId, String friendUserId) =>
      SupabaseService.client.from('group_memberships').insert({
        'group_id': groupId,
        'user_id': friendUserId,
      });

  /// Members of a group, for display names + the add-expense participant
  /// picker.
  static Future<List<AppUser>> members(String groupId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT members',
      table: 'group_memberships',
      call: () async {
        final rows = await SupabaseService.client
            .from('group_memberships')
            .select('users(*)')
            .eq('group_id', groupId);
        return (rows as List)
            .map(
              (r) => AppUser.fromJson(
                (r as Map<String, dynamic>)['users'] as Map<String, dynamic>,
              ),
            )
            .toList();
      },
    );
  }

  /// Renames a group. RLS `groups_update` allows any member, Splitwise-style
  /// (no author-only checks — see root MEMORY.md's RLS posture decision).
  static Future<void> renameGroup(String groupId, String newName) =>
      SupabaseService.client
          .from('groups')
          .update({'group_name': newName})
          .eq('id', groupId);

  static Future<void> setCurrency(String groupId, String currency) =>
      SupabaseService.client
          .from('groups')
          .update({'currency': currency})
          .eq('id', groupId);

  /// Removes a membership row — used for both "leave group" (self) and
  /// "remove member" (any member removing any other). RLS's
  /// `group_memberships_delete` already permits either, scoped only by
  /// group membership.
  static Future<void> removeMember(String groupId, String userId) =>
      SupabaseService.client
          .from('group_memberships')
          .delete()
          .eq('group_id', groupId)
          .eq('user_id', userId);

  /// Deletes a group outright. Cascades to memberships/expenses/splits/
  /// settlements/aliases (all ON DELETE CASCADE — verified against the live
  /// schema before wiring this up). Any member may delete, per RLS.
  static Future<void> deleteGroup(String groupId) =>
      SupabaseService.client.from('groups').delete().eq('id', groupId);
}
