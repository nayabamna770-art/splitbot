import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'supabase_service.dart';

const _uuid = Uuid();

/// Receipt photo upload to the private `receipts` Supabase storage bucket
/// (backend/migrations/006_categories_comments_receipts.sql). Object path is
/// `{group_id}/{filename}` — RLS on storage.objects checks the leading path
/// segment against group membership, so every receipt is scoped to its
/// group like everything else.
abstract final class ReceiptService {
  static Future<String> upload({
    required String groupId,
    required Uint8List bytes,
    required String extension,
  }) async {
    final path = '$groupId/${_uuid.v4()}.$extension';
    await SupabaseService.client.storage
        .from('receipts')
        .uploadBinary(path, bytes);
    return SupabaseService.client.storage
        .from('receipts')
        .createSignedUrl(path, 60 * 60 * 24 * 365);
  }
}
