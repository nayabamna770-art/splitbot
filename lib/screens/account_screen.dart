import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';
import '../services/supabase_service.dart';
import '../services/user_service.dart';
import '../widgets/ui_helpers.dart';
import '../widgets/widgets.dart';

/// Account tab — redesigned with a gradient profile hero header,
/// polished settings-style rows, and a branded sign-out button.
///
/// HIG compliance: settings-style inset grouped lists, 44pt tap targets,
/// semantic labels, system dynamic colors.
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
    } catch (_) {}
  }

  Future<void> _pickAvatar() async {
    AppHaptics.light();
    final source = await showCupertinoModalPopup<ImageSource>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.of(context).pop(ImageSource.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.of(context).pop(ImageSource.gallery),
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
      final ext =
          picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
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
            title: const Text('Couldn\u2019t update photo'),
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
          'Your groups and balances stay safe \u2014 you can log back in anytime.',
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
    final displayName = AuthService.displayName ?? '\u2014';
    final email = user?.email ?? '\u2014';
    final tint = AppTheme.primaryColor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(largeTitle: Text('Account')),
          SliverToBoxAdapter(
            child: Column(
              children: [
                // ── Profile hero ───────────────────────────────────────
                const SizedBox(height: AppTheme.space24),
                _ProfileHero(
                  displayName: displayName,
                  email: email,
                  avatarUrl: _avatarUrl,
                  uploading: _uploadingAvatar,
                  onPickAvatar: _pickAvatar,
                ),

                const SizedBox(height: AppTheme.space24),

                // ── Profile info ───────────────────────────────────────
                SectionCard(
                  header: 'PROFILE',
                  padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.space4),
                  child: Column(
                    children: [
                      _ProfileRow(
                        icon: CupertinoIcons.person_fill,
                        label: 'Name',
                        value: displayName,
                      ),
                      const CupertinoSeparator(indent: 48),
                      _ProfileRow(
                        icon: CupertinoIcons.envelope_fill,
                        label: 'Email',
                        value: email,
                      ),
                    ],
                  ),
                ),

                // ── Session ────────────────────────────────────────────
                SectionCard(
                  header: 'SESSION',
                  padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.space4),
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.space16,
                      vertical: AppTheme.space12,
                    ),
                    onPressed: _signingOut ? null : _confirmSignOut,
                    child: SizedBox(
                      height: AppTheme.minTapTarget,
                      child: Row(
                        children: [
                          if (_signingOut)
                            const Expanded(
                              child: Center(
                                  child: CupertinoActivityIndicator()),
                            )
                          else ...[
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppTheme.dangerColor(context)
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                CupertinoIcons.square_arrow_right,
                                color: AppTheme.dangerColor(context),
                                size: 17,
                              ),
                            ),
                            const SizedBox(width: AppTheme.space12),
                            Text(
                              'Sign Out',
                              style: TextStyle(
                                color: AppTheme.dangerColor(context),
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // ── App version footer ─────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.space24,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: tint.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(
                              AppTheme.radiusSmall),
                        ),
                        child: Icon(
                          CupertinoIcons.bolt_fill,
                          color: tint,
                          size: 22,
                        ),
                      ),
                      const SizedBox(height: AppTheme.space8),
                      Text(
                        'SplitBot',
                        style: AppTheme.footnote.copyWith(
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v1.0.0',
                        style: AppTheme.caption2,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ProfileHero — gradient banner with avatar and name
// ─────────────────────────────────────────────────────────────────────────────
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.displayName,
    required this.email,
    required this.avatarUrl,
    required this.uploading,
    required this.onPickAvatar,
  });

  final String displayName;
  final String email;
  final String? avatarUrl;
  final bool uploading;
  final VoidCallback onPickAvatar;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Avatar
        AvatarCard(
          url: avatarUrl,
          name: displayName == '\u2014' ? null : displayName,
          loading: uploading,
          fallbackIcon: CupertinoIcons.person_crop_circle_fill,
          semanticLabel: 'Profile photo, double tap to change',
          onTap: onPickAvatar,
          size: 100,
        ),

        const SizedBox(height: AppTheme.space12),

        // Name
        Text(
          displayName,
          style: AppTheme.title2,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 4),

        // Email badge
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.space12,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor(context).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          ),
          child: Text(
            email,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppTheme.primaryColor(context),
              letterSpacing: -0.1,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ProfileRow — settings-style info row
// ─────────────────────────────────────────────────────────────────────────────
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppTheme.minTapTarget,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.space16),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusXSmall),
              ),
              child: Icon(
                icon,
                size: 16,
                color: AppTheme.primaryColor(context),
              ),
            ),
            const SizedBox(width: AppTheme.space12),
            Text(label, style: AppTheme.body),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                style: AppTheme.caption,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}