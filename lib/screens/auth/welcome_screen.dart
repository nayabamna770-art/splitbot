import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/haptics.dart';
import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';

/// Landing screen for signed-out users: app identity + the single entry
/// point (Google OAuth). Email/password auth was deliberately dropped
/// (2026-07-14) in favor of Google-only — see frontend/MEMORY.md.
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
    AppHaptics.light();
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

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);

    return CupertinoPageScaffold(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x1F000000),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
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
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
