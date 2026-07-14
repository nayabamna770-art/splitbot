import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/env.dart';
import 'supabase_service.dart';

/// Background/terminated message handler. Must be a top-level function
/// annotated with `@pragma('vm:entry-point')` per the firebase_messaging
/// docs — it runs in its own isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Runs in a separate isolate: Firebase must be (re)initialized here before
  // using any other Firebase service. Data-only work goes here; do NOT touch
  // UI or expect app state.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase not configured on this build — nothing to do.
    return;
  }
  debugPrint(
    'PushService(bg): message ${message.messageId} data=${message.data}',
  );
  // TODO(Phase 4): handle data payloads (e.g. pre-fetch updated balances).
}

/// Firebase Cloud Messaging scaffolding.
///
/// Fully guarded: if the Firebase native config files are absent
/// (google-services.json / GoogleService-Info.plist — no Firebase project is
/// provisioned yet, see SETUP_AUTH_PUSH.md), [init] logs and returns and the
/// rest of the app runs normally.
///
/// Token lifecycle (agreed `device_tokens` table contract — created by the
/// backend migration):
///   user_id uuid, fcm_token text, platform text ('android'|'ios'),
///   updated_at timestamptz, PRIMARY KEY (user_id, fcm_token)
/// - Token rows are only written while a user is signed in.
/// - On sign-out, [AuthService.signOut] calls [unregisterCurrentToken]
///   BEFORE revoking the session so the RLS-guarded delete still works.
abstract final class PushService {
  static bool _firebaseReady = false;
  static bool get isAvailable => _firebaseReady;

  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<AuthState>? _authSub;

  /// Initializes Firebase + FCM wiring. Call once from `main()` after
  /// [SupabaseService.init]. Safe no-op when Firebase isn't configured.
  static Future<void> init() async {
    try {
      // No firebase_options.dart yet (flutterfire configure has not been run
      // — no Firebase project exists). Initialize from the native config
      // files instead; this throws when they are missing.
      //
      // TODO(provisioning): after running `flutterfire configure`, switch to:
      //   import '../firebase_options.dart';
      //   await Firebase.initializeApp(
      //     options: DefaultFirebaseOptions.currentPlatform,
      //   );
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (e) {
      debugPrint(
        'PushService: Firebase not configured yet — push disabled. '
        'See frontend/SETUP_AUTH_PUSH.md. ($e)',
      );
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    _foregroundSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
      (token) => _upsertToken(token),
      onError: (Object e) => debugPrint('PushService: token refresh error $e'),
    );

    // Register the token for whoever is (or becomes) signed in. Only runs
    // when Supabase itself is configured.
    if (Env.isConfigured) {
      _authSub = SupabaseService.client.auth.onAuthStateChange.listen((state) {
        final signedIn = switch (state.event) {
          AuthChangeEvent.signedIn => true,
          AuthChangeEvent.initialSession => state.session != null,
          _ => false,
        };
        if (signedIn) unawaited(registerToken());
      });
    }
  }

  /// Foreground message handler stub.
  static void _onForegroundMessage(RemoteMessage message) {
    debugPrint(
      'PushService(fg): message ${message.messageId} '
      'title=${message.notification?.title} data=${message.data}',
    );
    // TODO(Phase 4): show an in-app Cupertino banner / refresh balances.
  }

  /// Requests notification permission (iOS + Android 13+) and upserts the
  /// current FCM token for the signed-in user.
  static Future<void> registerToken() async {
    if (!_firebaseReady || !Env.isConfigured) return;
    if (SupabaseService.client.auth.currentUser == null) return;

    try {
      // Covers the iOS permission prompt and Android 13+ POST_NOTIFICATIONS.
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('PushService: notification permission denied');
        return; // Token would still work for data messages, but respect "no".
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await _upsertToken(token);
    } catch (e) {
      debugPrint('PushService: registerToken failed: $e');
    }
  }

  /// `device_tokens.user_id` is a foreign key to `public.users.id`, NOT the
  /// Supabase Auth user id (`auth.currentUser.id` / `auth.users.id`) — those
  /// are deliberately separate columns (see backend migration 002). Resolve
  /// the row created by the `handle_new_user` trigger before writing.
  static Future<String?> _resolvePublicUserId() async {
    final authUser = SupabaseService.client.auth.currentUser;
    if (authUser == null) return null;
    try {
      final row = await SupabaseService.client
          .from('users')
          .select('id')
          .eq('auth_user_id', authUser.id)
          .maybeSingle();
      return row?['id'] as String?;
    } catch (e) {
      debugPrint('PushService: failed to resolve public user id: $e');
      return null;
    }
  }

  static Future<void> _upsertToken(String token) async {
    if (!Env.isConfigured) return;
    final userId = await _resolvePublicUserId();
    if (userId == null) return; // Only register tokens for signed-in users.
    try {
      await SupabaseService.client.from('device_tokens').upsert({
        'user_id': userId,
        'fcm_token': token,
        'platform':
            defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,fcm_token');
      debugPrint('PushService: token registered for $userId');
    } catch (e) {
      debugPrint('PushService: token upsert failed: $e');
    }
  }

  /// Deletes this device's token row. Called by [AuthService.signOut] while
  /// the session is still valid.
  static Future<void> unregisterCurrentToken() async {
    if (!_firebaseReady || !Env.isConfigured) return;
    final userId = await _resolvePublicUserId();
    if (userId == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await SupabaseService.client
          .from('device_tokens')
          .delete()
          .eq('user_id', userId)
          .eq('fcm_token', token);
      debugPrint('PushService: token unregistered');
    } catch (e) {
      debugPrint('PushService: token unregister failed: $e');
    }
  }

  /// Test/hot-restart hygiene.
  static Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _foregroundSub?.cancel();
    await _authSub?.cancel();
  }
}
