import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/env.dart';
import '../core/haptics.dart';
import 'friends_service.dart';
import 'supabase_service.dart';
import 'user_service.dart';

/// Background/terminated message handler. Must be a top-level function
/// annotated with `@pragma('vm:entry-point')` per the firebase_messaging
/// docs — it runs in its own isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    return;
  }
  debugPrint(
    'PushService(bg): message ${message.messageId} data=${message.data}',
  );
  
  if (message.data['type'] == 'friend_request') {
    final title = message.data['title'] ?? 'New friend request';
    final body = message.data['body'] ?? '';
    final requestId = message.data['request_id'];

    final localNotifications = FlutterLocalNotificationsPlugin();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await localNotifications.initialize(
      settings: const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );

    final androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      channelDescription: 'This channel is used for important notification alerts.',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      actions: message.data['event'] == 'sent' && requestId != null
          ? <AndroidNotificationAction>[
              const AndroidNotificationAction(
                'accept_action',
                'Accept',
                showsUserInterface: true,
                cancelNotification: true,
              ),
              const AndroidNotificationAction(
                'decline_action',
                'Decline',
                showsUserInterface: true,
                cancelNotification: true,
              ),
            ]
          : null,
    );

    const iosDetails = DarwinNotificationDetails();

    await localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode(message.data),
    );
  }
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

  static final _localNotifications = FlutterLocalNotificationsPlugin();

  static Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    
    await _localNotifications.initialize(
      settings: const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );
  }

  static void _onLocalNotificationTap(NotificationResponse response) async {
    final payloadString = response.payload;
    if (payloadString == null) return;
    
    try {
      final payload = Map<String, String>.from(
        (jsonDecode(payloadString) as Map).cast<String, dynamic>(),
      );

      final actionId = response.actionId;
      final requestId = payload['request_id'];

      if (requestId != null) {
        if (actionId == 'accept_action') {
          await FriendsService.acceptRequest(requestId);
        } else if (actionId == 'decline_action') {
          await FriendsService.declineRequest(requestId);
        } else {
          _tapController.add(payload);
        }
      } else {
        _tapController.add(payload);
      }
    } catch (e) {
      debugPrint('Error handling local notification tap: $e');
    }
  }

  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;
  static StreamSubscription<AuthState>? _authSub;

  /// Emits a notification's `data` payload whenever the user taps it while
  /// the app is backgrounded (not terminated — see [initialNotificationData]
  /// for the cold-start case). main.dart listens to drive deep-linking.
  static final _tapController =
      StreamController<Map<String, String>>.broadcast();
  static Stream<Map<String, String>> get onNotificationTap =>
      _tapController.stream;

  /// The data payload of the notification that launched the app from
  /// terminated, if any — read once by main.dart after the first frame.
  static Map<String, String>? initialNotificationData;

  static Map<String, String> _stringData(RemoteMessage m) =>
      m.data.map((k, v) => MapEntry(k, '$v'));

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
      await _initLocalNotifications();
    } catch (e) {
      debugPrint(
        'PushService: Firebase not configured yet — push disabled. '
        'See frontend/SETUP_AUTH_PUSH.md. ($e)',
      );
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    _foregroundSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _tapController.add(_stringData(message)),
    );
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
      (token) => _upsertToken(token),
      onError: (Object e) => debugPrint('PushService: token refresh error $e'),
    );

    // Cold start: the app was launched by tapping a notification. Stash the
    // data for main.dart to consume once the widget tree/navigator exists.
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      initialNotificationData = _stringData(initialMessage);
    }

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

  /// Foreground message handler. Shows a native system tray notification even when the app is open.
  static void _onForegroundMessage(RemoteMessage message) async {
    debugPrint(
      'PushService(fg): message ${message.messageId} '
      'title=${message.notification?.title} data=${message.data}',
    );

    final title = message.notification?.title ?? message.data['title'] ?? 'SplitBot';
    final body = message.notification?.body ?? message.data['body'] ?? '';

    final isFriendRequest = message.data['type'] == 'friend_request';
    final requestId = message.data['request_id'];

    final androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      channelDescription: 'This channel is used for important notification alerts.',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      actions: isFriendRequest && message.data['event'] == 'sent' && requestId != null
          ? <AndroidNotificationAction>[
              const AndroidNotificationAction(
                'accept_action',
                'Accept',
                showsUserInterface: true,
                cancelNotification: true,
              ),
              const AndroidNotificationAction(
                'decline_action',
                'Decline',
                showsUserInterface: true,
                cancelNotification: true,
              ),
            ]
          : null,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    AppHaptics.medium();

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode(message.data),
    );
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

  static Future<void> _upsertToken(String token) async {
    if (!Env.isConfigured) return;
    final userId = await UserService.currentPublicUserId();
    if (userId == null) return; // Only register tokens for signed-in users.
    try {
      await SupabaseService.client.from('device_tokens').upsert({
        'user_id': userId,
        'fcm_token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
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
    final userId = await UserService.currentPublicUserId();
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
    await _openedAppSub?.cancel();
    await _authSub?.cancel();
  }
}
