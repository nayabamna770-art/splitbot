import 'package:flutter/cupertino.dart';

/// Shown instead of the app when the Supabase env placeholders are empty
/// (pre-provisioning). Friendly, non-crashing dead end with instructions.
class NotConfiguredScreen extends StatelessWidget {
  const NotConfiguredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);
    return CupertinoPageScaffold(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                CupertinoIcons.wrench_fill,
                size: 64,
                color: CupertinoTheme.of(context).primaryColor,
              ),
              const SizedBox(height: 20),
              const Text(
                'SplitBot isn’t set up yet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                'This build has no Supabase credentials, so there’s nothing '
                'to sign in to yet.\n\n'
                'Rebuild the app with:\n'
                'flutter run \\\n'
                '  --dart-define=SUPABASE_URL=... \\\n'
                '  --dart-define=SUPABASE_ANON_KEY=...\n\n'
                'Full provisioning steps: frontend/SETUP_AUTH_PUSH.md',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: secondaryLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
