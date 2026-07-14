import 'auth_service.dart';
import 'supabase_service.dart';

/// Resolves the signed-in Supabase Auth user to their `public.users.id`.
///
/// These are deliberately separate ids (see backend migration 002's
/// `handle_new_user` trigger) — `auth.currentUser.id` is the Auth user id,
/// but every foreign key in the schema (expenses.payer_id, device_tokens.
/// user_id, etc.) points at `public.users.id`. Anything writing to those
/// tables must resolve through here, not use the raw auth id directly (a
/// bug in push_service.dart hit exactly this — see frontend/MEMORY.md).
abstract final class UserService {
  static String? _cachedAuthUserId;
  static String? _cachedPublicUserId;

  /// Returns the current user's `public.users.id`, or null if signed out
  /// or the row hasn't been created yet.
  static Future<String?> currentPublicUserId() async {
    final authUser = AuthService.currentUser;
    if (authUser == null) {
      _cachedAuthUserId = null;
      _cachedPublicUserId = null;
      return null;
    }
    if (_cachedPublicUserId != null && _cachedAuthUserId == authUser.id) {
      return _cachedPublicUserId;
    }
    final row = await SupabaseService.client
        .from('users')
        .select('id')
        .eq('auth_user_id', authUser.id)
        .maybeSingle();
    _cachedAuthUserId = authUser.id;
    _cachedPublicUserId = row?['id'] as String?;
    return _cachedPublicUserId;
  }

  /// Clear the cache (call on sign-out).
  static void clearCache() {
    _cachedAuthUserId = null;
    _cachedPublicUserId = null;
  }
}
