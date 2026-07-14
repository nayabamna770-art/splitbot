import 'package:uuid/uuid.dart';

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
    final rows = await SupabaseService.client
        .from('group_memberships')
        .select('groups(*)')
        .eq('user_id', userId);
    return (rows as List)
        .map((r) => Group.fromJson((r as Map<String, dynamic>)['groups'] as Map<String, dynamic>))
        .toList();
  }

  /// Creates a group and adds the caller as its first member.
  ///
  /// The id is generated client-side rather than left to the DB default and
  /// read back via `.select()` — RLS's `groups_select` policy requires group
  /// membership to see a row, but membership doesn't exist until the second
  /// insert below, so a chained `insert().select()` (which does an implicit
  /// `RETURNING`, itself subject to the SELECT policy) fails with "new row
  /// violates row-level security policy" even though the INSERT itself is
  /// allowed. Knowing the id upfront sidesteps the ordering problem entirely
  /// — confirmed via a live RLS repro against the Supabase project.
  static Future<Group> createGroup(String name) async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) {
      throw StateError('Not signed in.');
    }
    final id = _uuid.v4();
    await SupabaseService.client.from('groups').insert({
      'id': id,
      'group_name': name,
    });
    await SupabaseService.client
        .from('group_memberships')
        .insert({'group_id': id, 'user_id': userId});
    return Group(id: id, groupName: name, currency: 'PKR');
  }

  /// Members of a group, for display names + the add-expense participant
  /// picker.
  static Future<List<AppUser>> members(String groupId) async {
    final rows = await SupabaseService.client
        .from('group_memberships')
        .select('users(*)')
        .eq('group_id', groupId);
    return (rows as List)
        .map((r) => AppUser.fromJson((r as Map<String, dynamic>)['users'] as Map<String, dynamic>))
        .toList();
  }
}
