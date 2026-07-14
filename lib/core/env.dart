/// Environment configuration for SplitBot.
///
/// Defaults below point at the live `splitbot` Supabase project (dev). This
/// is safe: the publishable key is *meant* to ship inside client binaries —
/// RLS (see backend/migrations/002_auth_rls_devices.sql), not key secrecy,
/// is what protects data. The service-role/"secret" key must NEVER appear
/// here or anywhere in this app (see root ARCHITECTURE.md §7 / NFR-3).
///
/// `--dart-define` still works and overrides these defaults, e.g. to point
/// a build at a different (staging/prod) Supabase project:
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
abstract final class Env {
  /// Supabase project URL, e.g. https://xyzcompany.supabase.co
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hgizswsfnbzdlytchfss.supabase.co',
  );

  /// Supabase publishable (public) API key. NEVER the secret/service-role key.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_0sdKoXGWRNG-KB0Rx1mJ6A_lH000d1y',
  );

  /// Whether the Supabase credentials have been provided.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
