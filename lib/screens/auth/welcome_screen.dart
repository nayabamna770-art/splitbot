import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';
import 'log_in_screen.dart';
import 'sign_up_screen.dart';

/// Landing screen for signed-out users: app identity + the three entry
/// points (Google OAuth, email sign-up, email log-in).
///
/// iOS-onboarding style: centered identity block, stacked full-width actions
/// pinned to the bottom safe area.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _googleInFlight = false;
  String? _error;

  Future<void> _continueWithGoogle() async {
    setState(() {
      _googleInFlight = true;
      _error = null;
    });
    try {
      // Opens the external browser; the session arrives asynchronously via
      // the splitbot://auth-callback deep link + onAuthStateChange (the auth
      // gate swaps to the tab shell on signedIn).
      await AuthService.signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t open Google sign-in. Try again.');
      }
    } finally {
      if (mounted) setState(() => _googleInFlight = false);
    }
  }

  void _push(Widget screen) {
    setState(() => _error = null);
    Navigator.of(context).push(
      CupertinoPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tint = CupertinoTheme.of(context).primaryColor;
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);

    return CupertinoPageScaffold(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              Icon(
                CupertinoIcons.money_dollar_circle_fill,
                size: 88,
                color: tint,
              ),
              const SizedBox(height: 20),
              const Text(
                'SplitBot',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Split expenses with friends —\nright from WhatsApp.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, color: secondaryLabel),
              ),
              const Spacer(flex: 4),
              ErrorBanner(message: _error),
              GoogleSignInButton(
                onPressed: _continueWithGoogle,
                isLoading: _googleInFlight,
              ),
              const SizedBox(height: 12),
              CupertinoButton.filled(
                borderRadius: BorderRadius.circular(25),
                onPressed: () => _push(const SignUpScreen()),
                child: const Text(
                  'Sign up with email',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              CupertinoButton(
                onPressed: () => _push(const LogInScreen()),
                child: const Text('Log in'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
