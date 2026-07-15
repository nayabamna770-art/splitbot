import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/haptics.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';
import '../services/supabase_service.dart';
import '../services/user_service.dart';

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
  bool _uploadingAvatar = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) return;
    try {
      final row = await SupabaseService.client
          .from('users')
          .select('avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (mounted) setState(() => _avatarUrl = row?['avatar_url'] as String?);
    } catch (_) {
      // Avatar is decorative — silently keep the placeholder on failure.
    }
  }

  Future<void> _pickAvatar() async {
    AppHaptics.light();
    final source = await showCupertinoModalPopup<ImageSource>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop(ImageSource.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
            child: const Text('Choose from Library'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : 'jpg';
      final url = await AvatarService.upload(
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      if (mounted) setState(() => _avatarUrl = url);
    } catch (e) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn’t update photo'),
            content: Text('$e'),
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
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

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
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _uploadingAvatar ? null : _pickAvatar,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ClipOval(
                        child: SizedBox(
                          width: 88,
                          height: 88,
                          child: _uploadingAvatar
                              ? const Center(
                                  child: CupertinoActivityIndicator(),
                                )
                              : _avatarUrl != null
                              ? Image.network(
                                  _avatarUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stack) => Icon(
                                    CupertinoIcons.person_crop_circle_fill,
                                    size: 88,
                                    color: CupertinoColors.systemGrey2
                                        .resolveFrom(context),
                                  ),
                                )
                              : Icon(
                                  CupertinoIcons.person_crop_circle_fill,
                                  size: 88,
                                  color: CupertinoColors.systemGrey2
                                      .resolveFrom(context),
                                ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: CupertinoColors.activeBlue.resolveFrom(
                            context,
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: CupertinoColors.systemBackground.resolveFrom(
                              context,
                            ),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          CupertinoIcons.camera_fill,
                          size: 14,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
