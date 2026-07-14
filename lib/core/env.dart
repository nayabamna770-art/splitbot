/// Environment configuration for SplitBot.
///
/// TODO: Fill in the Supabase project URL and **anon** key before running.
/// - Values come from the Supabase dashboard (Project Settings -> API).
/// - Use ONLY the anon (public) key here. The service-role key must NEVER
///   ship in the Flutter client (see root ARCHITECTURE.md section 7 / NFR-3).
/// - For real builds prefer `--dart-define` over hardcoding:
///     flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
abstract final class Env {
  /// Supabase project URL, e.g. https://xyzcompany.supabase.co
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '', // TODO: set via --dart-define or replace placeholder
  );

  /// Supabase publishable/anon (public) API key. NEVER the service-role
  /// (or new "secret") key. New Supabase projects issue `sb_publishable_...`
  /// keys; legacy anon JWTs work too.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '', // TODO: set via --dart-define or replace placeholder
  );

  /// Whether the Supabase credentials have been provided.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
