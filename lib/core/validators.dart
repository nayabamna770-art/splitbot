/// Client-side form validation for the auth screens.
///
/// Each validator returns an error message, or null when the value is valid.
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// Keep in sync with the Supabase Auth minimum password length setting
  /// (dashboard default is 6; we enforce 8 in the UI for better hygiene).
  static const int minPasswordLength = 8;

  static String? displayName(String value) {
    if (value.trim().isEmpty) return 'Enter your name.';
    if (value.trim().length > 100) return 'Name is too long.';
    return null;
  }

  static String? email(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Enter your email.';
    if (!_email.hasMatch(v)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String value) {
    if (value.isEmpty) return 'Enter a password.';
    if (value.length < minPasswordLength) {
      return 'Use at least $minPasswordLength characters.';
    }
    return null;
  }

  static String? confirmPassword(String value, String original) {
    if (value.isEmpty) return 'Confirm your password.';
    if (value != original) return 'Passwords don’t match.';
    return null;
  }
}
