import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';

/// Email sign-up: display name, email, password + confirm, with inline
/// validation. After a successful signUp (email confirmations enabled) it
/// swaps to a "check your email" state.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _submitError;

  bool _submitting = false;
  bool _awaitingConfirmation = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool _validate() {
    setState(() {
      _nameError = Validators.displayName(_nameController.text);
      _emailError = Validators.email(_emailController.text);
      _passwordError = Validators.password(_passwordController.text);
      _confirmError = Validators.confirmPassword(
        _confirmController.text,
        _passwordController.text,
      );
    });
    return _nameError == null &&
        _emailError == null &&
        _passwordError == null &&
        _confirmError == null;
  }

  Future<void> _submit() async {
    if (_submitting || !_validate()) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final response = await AuthService.signUpWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _nameController.text.trim(),
      );
      if (!mounted) return;
      if (response.session == null) {
        // Email confirmations are on: no session until the link is clicked.
        setState(() => _awaitingConfirmation = true);
      }
      // If a session exists (confirmations disabled), the auth gate reacts
      // to the signedIn event and replaces this flow with the tab shell.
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
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Sign Up'),
        previousPageTitle: 'Back',
      ),
      child: SafeArea(
        child: _awaitingConfirmation
            ? _CheckYourEmail(email: _emailController.text.trim())
            : _buildForm(context),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);
    return SingleChildScrollView(
      // Keeps fields visible above the keyboard.
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Create your account',
              style: CupertinoTheme.of(
                context,
              ).textTheme.navLargeTitleTextStyle,
            ),
            const SizedBox(height: 8),
            Text(
              'Your name is what friends see in groups.',
              style: TextStyle(fontSize: 15, color: secondaryLabel),
            ),
            const SizedBox(height: 24),
            ErrorBanner(message: _submitError),
            AuthTextField(
              controller: _nameController,
              placeholder: 'Display name',
              errorText: _nameError,
              enabled: !_submitting,
              keyboardType: TextInputType.name,
              autofillHints: const [AutofillHints.name],
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 12),
            AuthTextField(
              controller: _emailController,
              placeholder: 'Email',
              errorText: _emailError,
              enabled: !_submitting,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onChanged: (_) {
                if (_emailError != null) setState(() => _emailError = null);
              },
            ),
            const SizedBox(height: 12),
            AuthTextField(
              controller: _passwordController,
              placeholder: 'Password',
              errorText: _passwordError,
              enabled: !_submitting,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) {
                if (_passwordError != null) {
                  setState(() => _passwordError = null);
                }
              },
            ),
            const SizedBox(height: 12),
            AuthTextField(
              controller: _confirmController,
              placeholder: 'Confirm password',
              errorText: _confirmError,
              enabled: !_submitting,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) {
                if (_confirmError != null) {
                  setState(() => _confirmError = null);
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
                      'Create Account',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Post-signUp state: tell the user to confirm via the email link.
class _CheckYourEmail extends StatelessWidget {
  const _CheckYourEmail({required this.email});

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
            CupertinoIcons.envelope_open_fill,
            size: 64,
            color: CupertinoTheme.of(context).primaryColor,
          ),
          const SizedBox(height: 20),
          const Text(
            'Check your email',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'We sent a confirmation link to\n$email.\n'
            'Tap it, then come back and log in.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: secondaryLabel),
          ),
          const SizedBox(height: 24),
          CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back to log in'),
          ),
        ],
      ),
    );
  }
}
