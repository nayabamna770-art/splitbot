// Widget tests for the SplitBot shell + auth flow.
//
// `Env` now bakes in real Supabase credentials as compile-time defaults (see
// core/env.dart), so `SplitBotApp` itself builds the live `AuthGate`, which
// touches `Supabase.instance` — only initialized by `main()`, not in tests.
// So these tests pump screens/shells directly rather than the full app, and
// only exercise paths that don't hit the network (client-side validation
// runs before any Supabase call). `NotConfiguredScreen` is still tested in
// isolation since it's reachable whenever Env.isConfigured is false (e.g. a
// build pointed at an empty --dart-define).

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitbot/main.dart' show HomeShell;
import 'package:splitbot/screens/auth/sign_up_screen.dart';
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

  testWidgets('tab shell shows the three tabs', (tester) async {
    await tester.pumpWidget(wrap(const HomeShell()));

    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.text('Groups'), findsWidgets);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Account'), findsWidgets);
  });

  testWidgets('welcome screen offers all three auth entry points', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    expect(find.text('SplitBot'), findsOneWidget);
    expect(find.byType(GoogleSignInButton), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Sign up with email'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('sign-up validates inline before calling Supabase', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const SignUpScreen()));

    // Submit the empty form: every field should show an inline error and no
    // network call is attempted (validation short-circuits).
    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter a password.'), findsOneWidget);
    expect(find.text('Confirm your password.'), findsOneWidget);

    // Mismatched passwords caught client-side too.
    await tester.enterText(
      find.byType(CupertinoTextField).at(2),
      'password-one',
    );
    await tester.enterText(
      find.byType(CupertinoTextField).at(3),
      'password-two',
    );
    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Passwords don’t match.'), findsOneWidget);
  });
}
