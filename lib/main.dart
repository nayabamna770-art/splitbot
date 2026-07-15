import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, Session;

import 'core/deep_link_handler.dart';
import 'core/env.dart';
import 'core/haptics.dart';
import 'core/theme.dart';
import 'screens/account_screen.dart';
import 'screens/activity_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/friends_screen.dart';
import 'screens/groups_screen.dart';
import 'screens/not_configured_screen.dart';
import 'services/auth_service.dart';
import 'services/push_service.dart';
import 'services/supabase_service.dart';

/// Root navigator, so notification-tap deep-linking (see
/// core/deep_link_handler.dart) can push a screen regardless of which tab
/// is currently active — PushService has no widget context of its own.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Lets deep-link handling switch tabs (e.g. jump to Friends for a
/// friend-request notification) without needing a BuildContext of its own.
final homeTabController = CupertinoTabController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable max refresh rate (90Hz, 120Hz, 144Hz, etc on modern phones).
  // By default, Flutter caps at 60fps for battery/heat concerns, but modern
  // phones support higher rates. This makes animations and scrolling buttery smooth.
  // Safely ignored on older devices that don't support high refresh rates.
  unawaited(
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  );
  try {
    // This requests the highest available refresh rate (90Hz, 120Hz, etc).
    // The native layer handles this via DisplayManager on Android 10+.
    const platform = MethodChannel('com.splitbot.splitbot/display');
    await platform.invokeMethod('setMaxRefreshRate');
  } catch (e) {
    // Silently ignore if the channel isn't available (older devices, dev builds)
    debugPrint('High refresh rate not available: $e');
  }

  // Supabase bootstrap. No-op until credentials are set via --dart-define
  // (see lib/core/env.dart). Anon/publishable key ONLY — never service-role.
  await SupabaseService.init();

  // FCM scaffolding. No-op with a debug log until a Firebase project is
  // provisioned (see SETUP_AUTH_PUSH.md).
  await PushService.init();

  PushService.onNotificationTap.listen(
    (data) => handleNotificationTap(data, rootNavigatorKey),
  );
  final initialNotification = PushService.initialNotificationData;
  if (initialNotification != null) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => handleNotificationTap(initialNotification, rootNavigatorKey),
    );
  }

  runApp(const SplitBotApp());
}

/// Forces iOS-style bouncing overscroll everywhere, on both platforms —
/// Android's default `ClampingScrollPhysics` reads as distinctly non-iOS the
/// instant you drag past a list's edge. Also strips Android's default glow
/// overscroll indicator, which would otherwise still paint under the bounce.
class _AppScrollBehavior extends CupertinoScrollBehavior {
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}

/// SplitBot root widget.
///
/// Cupertino-first design language on both platforms — see frontend/DESIGN.md.
class SplitBotApp extends StatelessWidget {
  const SplitBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'SplitBot',
      navigatorKey: rootNavigatorKey,
      // No fixed brightness: follows the system light/dark setting.
      theme: AppTheme.adaptive,
      builder: (context, child) =>
          ScrollConfiguration(behavior: _AppScrollBehavior(), child: child!),
      home: Env.isConfigured ? const AuthGate() : const NotConfiguredScreen(),
    );
  }
}

/// Routes between the signed-out auth flow and the signed-in tab shell by
/// listening to Supabase auth state. Only built when [Env.isConfigured] —
/// unconfigured builds show [NotConfiguredScreen] instead of crashing on
/// `Supabase.instance`.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSub;
  Session? _session;

  @override
  void initState() {
    super.initState();
    _session = AuthService.currentSession;
    _authSub = AuthService.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() => _session = state.session);
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _session == null ? const WelcomeScreen() : const HomeShell();
  }
}

/// Bottom-tab shell: Groups | Friends | Activity | Account.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      controller: homeTabController,
      tabBar: CupertinoTabBar(
        onTap: (_) => AppHaptics.light(),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.person_3),
            activeIcon: Icon(CupertinoIcons.person_3_fill),
            label: 'Groups',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.person_2),
            activeIcon: Icon(CupertinoIcons.person_2_fill),
            label: 'Friends',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.list_bullet),
            label: 'Activity',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.person_crop_circle),
            activeIcon: Icon(CupertinoIcons.person_crop_circle_fill),
            label: 'Account',
          ),
        ],
      ),
      tabBuilder: (context, index) {
        return CupertinoTabView(
          builder: (context) => switch (index) {
            0 => const GroupsScreen(),
            1 => const FriendsScreen(),
            2 => const ActivityScreen(),
            _ => const AccountScreen(),
          },
        );
      },
    );
  }
}
