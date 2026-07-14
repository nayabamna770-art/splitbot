import 'package:supabase_flutter/supabase_flutter.dart';

import 'push_service.dart';
import 'supabase_service.dart';

/// Deep link Supabase redirects back to after OAuth / email flows.
///
/// Registered in AndroidManifest.xml (intent-filter) and ios/Runner/Info.plist
/// (CFBundleURLTypes), and it must be added to the Supabase dashboard under
/// Auth -> URL Configuration -> Redirect URLs (see SETUP_AUTH_PUSH.md).
const String kAuthRedirectUrl = 'splitbot://auth-callback';

/// Thin wrapper around Supabase Auth (GoTrue).
///
/// All methods assume [SupabaseService.init] has completed with real
/// credentials — the auth UI is only reachable when `Env.isConfigured` is
/// true (see the auth gate in `main.dart`).
///
/// Google sign-in currently uses the **web OAuth flow via deep link**
/// (`signInWithOAuth` -> external browser -> `splitbot://auth-callback`).
/// A future upgrade is native `google_sign_in` + `signInWithIdToken`, which
/// skips the browser round-trip — documented in SETUP_AUTH_PUSH.md, not
/// implemented yet.
abstract final class AuthService {
  static GoTrueClient get _auth => SupabaseService.client.auth;

  /// The signed-in auth user, or null.
  static User? get currentUser => _auth.currentUser;

  /// Current session, or null when signed out.
  static Session? get currentSession => _auth.currentSession;

  /// Auth state stream (also emits the initial session on subscribe).
  static Stream<AuthState> get onAuthStateChange => _auth.onAuthStateChange;

  /// Display name from user metadata (set at sign-up; Google provides its
  /// own `name`/`full_name` claims).
  static String? get displayName {
    final meta = currentUser?.userMetadata;
    if (meta == null) return null;
    for (final key in ['display_name', 'full_name', 'name']) {
      final value = meta[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// Email/password sign-up. [displayName] is passed in `data` so the DB
  /// trigger on `auth.users` can populate `users.display_name`.
  ///
  /// With email confirmations enabled (the default we provision with), the
  /// returned [AuthResponse.session] is null until the user confirms —
  /// callers should show a "check your email" state in that case.
  static Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) {
    return _auth.signUp(
      email: email,
      password: password,
      data: {'display_name': displayName},
      emailRedirectTo: kAuthRedirectUrl,
    );
  }

  /// Email/password sign-in.
  static Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _auth.signInWithPassword(email: email, password: password);
  }

  /// Google sign-in via the Supabase-hosted web OAuth flow.
  ///
  /// Opens the external browser; Supabase redirects back to
  /// [kAuthRedirectUrl], which `supabase_flutter` picks up (app_links) and
  /// turns into a session + `signedIn` auth event. Returns true if the
  /// browser launch succeeded (NOT that sign-in completed — completion
  /// arrives asynchronously via [onAuthStateChange]).
  static Future<bool> signInWithGoogle() {
    return _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kAuthRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// Sends a password-recovery email. The link redirects to
  /// [kAuthRedirectUrl]; `supabase_flutter` emits a `passwordRecovery` auth
  /// event, which the auth gate answers by presenting the new-password
  /// screen.
  static Future<void> resetPassword(String email) {
    return _auth.resetPasswordForEmail(email, redirectTo: kAuthRedirectUrl);
  }

  /// Sets a new password for the signed-in user (password-recovery flow).
  static Future<UserResponse> updatePassword(String newPassword) {
    return _auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Signs out. Removes this device's FCM token row first (while the JWT is
  /// still valid — RLS would reject the delete after sign-out).
  static Future<void> signOut() async {
    await PushService.unregisterCurrentToken();
    await _auth.signOut();
  }
}
