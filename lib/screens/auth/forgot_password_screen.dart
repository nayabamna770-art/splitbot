import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';

/// Forgot-password: sends a recovery email via `resetPasswordForEmail`.
///
/// The email link redirects to `splitbot://auth-callback`; supabase_flutter
/// turns that into a `passwordRecovery` auth event and the auth gate
/// presents [NewPasswordScreen] (see `main.dart`).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _emailController;
  String? _emailError;
  String? _submitError;
  bool _submitting = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _emailError = Validators.email(_emailController.text));
    if (_emailError != null) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await AuthService.resetPassword(_emailController.text.trim());
      if (mounted) setState(() => _sent = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _submitError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = 'Something went wrong. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Reset Password'),
        previousPageTitle: 'Log In',
      ),
      child: SafeArea(
        child: _sent
            ? _SentState(email: _emailController.text.trim())
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Forgot your password?',
                      style: CupertinoTheme.of(
                        context,
                      ).textTheme.navLargeTitleTextStyle,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter your email and we’ll send you a reset link.',
                      style: TextStyle(fontSize: 15, color: secondaryLabel),
                    ),
                    const SizedBox(height: 24),
                    ErrorBanner(message: _submitError),
                    AuthTextField(
                      controller: _emailController,
                      placeholder: 'Email',
                      errorText: _emailError,
                      enabled: !_submitting,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.email],
                      onChanged: (_) {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 24),
                    CupertinoButton.filled(
                      borderRadius: BorderRadius.circular(25),
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const CupertinoActivityIndicator()
                          : const Text(
                              'Send Reset Link',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SentState extends StatelessWidget {
  const _SentState({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            CupertinoIcons.paperplane_fill,
            size: 64,
            color: CupertinoTheme.of(context).primaryColor,
          ),
          const SizedBox(height: 20),
          const Text(
            'Reset link sent',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'If an account exists for\n$email,\n'
            'you’ll get an email with a reset link. '
            'Open it on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: secondaryLabel),
          ),
          const SizedBox(height: 24),
          CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}
