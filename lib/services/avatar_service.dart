import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'supabase_service.dart';
import 'user_service.dart';

/// Profile photo upload to the public `avatars` Supabase storage bucket
/// (backend/migrations/007_avatars_bucket.sql). Object path is
/// `{user_id}/avatar.{ext}` — RLS on storage.objects only lets a user write
/// under their own folder; the bucket is public so anyone can read (needed
/// to show other users' avatars in Friends/Groups lists).
abstract final class AvatarService {
  static Future<String> _uploadAndVersion(String path, Uint8List bytes) async {
    await SupabaseService.client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    // Cache-bust: same path every time, so append a version query param or
    // clients (including this one) will show the stale cached image.
    final url = SupabaseService.client.storage
        .from('avatars')
        .getPublicUrl(path);
    return '$url?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  static Future<String> upload({
    required Uint8List bytes,
    required String extension,
  }) async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) throw StateError('Not signed in.');

    final versioned = await _uploadAndVersion(
      '$userId/avatar.$extension',
      bytes,
    );
    await SupabaseService.client
        .from('users')
        .update({'avatar_url': versioned})
        .eq('id', userId);

    return versioned;
  }

  /// Group icon — path `groups/{group_id}/avatar.*`, RLS-scoped to group
  /// members (backend/migrations/008_group_avatars.sql).
  static Future<String> uploadForGroup({
    required String groupId,
    required Uint8List bytes,
    required String extension,
  }) async {
    final versioned = await _uploadAndVersion(
      'groups/$groupId/avatar.$extension',
      bytes,
    );
    await SupabaseService.client
        .from('groups')
        .update({'avatar_url': versioned})
        .eq('id', groupId);

    return versioned;
  }
}
