// Widget tests for the SplitBot shell + auth flow.
//
// `Env` now bakes in real Supabase credentials as compile-time defaults (see
// core/env.dart), so `SplitBotApp` itself builds the live `AuthGate`, which
// touches `Supabase.instance` — only initialized by `main()`, not in tests.
// So these tests pump screens/shells directly rather than the full app.
// `NotConfiguredScreen` is still tested in isolation since it's reachable
// whenever Env.isConfigured is false (e.g. a build pointed at an empty
// --dart-define). Auth is Google-only (2026-07-14) — no email/password
// forms to validate here anymore.

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitbot/main.dart' show HomeShell;
import 'package:splitbot/screens/auth/welcome_screen.dart';
import 'package:splitbot/screens/not_configured_screen.dart';
import 'package:splitbot/widgets/widgets.dart';

Widget wrap(Widget child) => CupertinoApp(home: child);

void main() {
  testWidgets('not-configured screen renders its message', (tester) async {
    await tester.pumpWidget(wrap(const NotConfiguredScreen()));

    expect(find.byType(NotConfiguredScreen), findsOneWidget);
    expect(find.text('SplitBot isn’t set up yet'), findsOneWidget);
  });

  testWidgets('tab shell shows all four tabs', (tester) async {
    await tester.pumpWidget(wrap(const HomeShell()));

    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.text('Groups'), findsWidgets);
    expect(find.text('Friends'), findsWidgets);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Account'), findsWidgets);
  });

  testWidgets('welcome screen offers Google sign-in only', (tester) async {
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    expect(find.text('SplitBot'), findsOneWidget);
    expect(find.byType(GoogleSignInButton), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });
}
