import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../services/auth_service.dart';

/// Account tab: the signed-in user's identity + sign-out (with an iOS
/// action-sheet confirmation). Settings-style inset-grouped lists per
/// DESIGN.md.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _signingOut = false;

  Future<void> _confirmSignOut() async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Sign out of SplitBot?'),
        message: const Text(
          'Your groups and balances stay safe — you can log back in anytime.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    AppHaptics.medium();
    setState(() => _signingOut = true);
    try {
      await AuthService.signOut();
      // Auth gate swaps back to the welcome flow on the signedOut event.
    } catch (_) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Sign-out failed'),
            content: const Text('Check your connection and try again.'),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;
    final displayName = AuthService.displayName ?? '—';
    final email = user?.email ?? '—';

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(largeTitle: Text('Account')),
          SliverToBoxAdapter(
            child: Column(
              children: [
                CupertinoListSection.insetGrouped(
                  header: const Text('PROFILE'),
                  children: [
                    CupertinoListTile.notched(
                      leading: const Icon(CupertinoIcons.person_fill),
                      title: const Text('Name'),
                      additionalInfo: Text(displayName),
                    ),
                    CupertinoListTile.notched(
                      leading: const Icon(CupertinoIcons.envelope_fill),
                      title: const Text('Email'),
                      additionalInfo: Text(email),
                    ),
                  ],
                ),
                CupertinoListSection.insetGrouped(
                  children: [
                    CupertinoListTile.notched(
                      title: _signingOut
                          ? const Center(child: CupertinoActivityIndicator())
                          : Text(
                              'Sign Out',
                              style: TextStyle(
                                color: CupertinoColors.systemRed.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                      onTap: _signingOut ? null : _confirmSignOut,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
