import 'package:flutter/cupertino.dart';

import '../core/theme.dart';

/// Shown instead of the app when the Supabase env placeholders are empty
/// (pre-provisioning). Friendly, non-crashing dead end with instructions.
class NotConfiguredScreen extends StatelessWidget {
  const NotConfiguredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = AppTheme.textSecondary.resolveFrom(context);

    return CupertinoPageScaffold(
      backgroundColor: AppTheme.screenBackground.resolveFrom(context),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.space32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppTheme.warning.resolveFrom(context).withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    CupertinoIcons.wrench_fill,
                    size: 40,
                    color: AppTheme.warning.resolveFrom(context),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space24),
              const Text(
                'SplitBot isn\u2019t set up yet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppTheme.space12),
              Text(
                'This build has no Supabase credentials, so there\u2019s '
                'nothing to sign in to yet.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.4, color: secondaryLabel),
              ),
              const SizedBox(height: AppTheme.space24),
              Text(
                'REBUILD WITH',
                textAlign: TextAlign.center,
                style: AppTheme.headline.copyWith(
                  color: secondaryLabel,
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTheme.space16),
                decoration: BoxDecoration(
                  color: AppTheme.cardBackground.resolveFrom(context),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                ),
                child: const Text(
                  'flutter run \\\n'
                  '  --dart-define=SUPABASE_URL=... \\\n'
                  '  --dart-define=SUPABASE_ANON_KEY=...',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                    color: CupertinoColors.label,
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space20),
              Text(
                'Full provisioning steps: frontend/SETUP_AUTH_PUSH.md',
                textAlign: TextAlign.center,
                style: AppTheme.caption.copyWith(color: secondaryLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}