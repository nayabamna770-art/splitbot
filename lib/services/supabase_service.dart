import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/env.dart';

/// Thin wrapper around the Supabase client.
///
/// The client is initialized once at app startup (see `main.dart`) and
/// accessed everywhere else through [SupabaseService.client].
///
/// Uses the anon key + Supabase Auth; RLS on the server restricts rows to
/// groups the signed-in user belongs to (root ARCHITECTURE.md §5).
abstract final class SupabaseService {
  /// Initializes Supabase. No-op if credentials are not configured yet,
  /// so the scaffolded app can still run before provisioning.
  static Future<void> init() async {
    if (!Env.isConfigured) return;
    await Supabase.initialize(
      url: Env.supabaseUrl,
      // Publishable (formerly "anon") key. Legacy anon JWTs also work here.
      publishableKey: Env.supabaseAnonKey,
    );
  }

  /// The global Supabase client. Only valid after [init] has completed
  /// with real credentials.
  static SupabaseClient get client => Supabase.instance.client;
}
