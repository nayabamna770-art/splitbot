import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/avatar_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/user_avatar.dart';

const _currencies = ['PKR', 'USD', 'EUR', 'GBP', 'INR', 'AED', 'SAR'];

/// Group settings (Splitwise-style "Group settings" sheet): rename, change
/// currency, manage members (add from friends, remove), leave, or delete
/// the group outright. All writes go straight to Supabase via RLS — no
/// backend computation involved (same rationale as GroupsService).
class GroupSettingsScreen extends StatefulWidget {
  const GroupSettingsScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  final String groupId;
  final String groupName;

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen> {
  late final _nameController = TextEditingController(text: widget.groupName);
  Future<(Group?, List<AppUser>, List<FriendRequest>, String?)>? _data;
  bool _busy = false;
  bool _uploadingAvatar = false;

  Future<void> _pickGroupAvatar() async {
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
      await AvatarService.uploadForGroup(
        groupId: widget.groupId,
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn’t update group photo', e);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (!mounted) return;
    setState(() {
      _data = _fetch();
    });
  }

  Future<(Group?, List<AppUser>, List<FriendRequest>, String?)> _fetch() async {
    final results = await (
      GroupsService.myGroups(),
      GroupsService.members(widget.groupId),
      FriendsService.friends(),
      UserService.currentPublicUserId(),
    ).wait;
    Group? group;
    for (final g in results.$1) {
      if (g.id == widget.groupId) {
        group = g;
        break;
      }
    }
    return (group, results.$2, results.$3, results.$4);
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || name == widget.groupName) return;
    AppHaptics.light();
    try {
      await GroupsService.renameGroup(widget.groupId, name);
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn’t rename group', e);
    }
  }

  Future<void> _pickCurrency(String current) async {
    AppHaptics.light();
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Group currency'),
        actions: [
          for (final c in _currencies)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(c),
              child: Text(c == current ? '$c ✓' : c),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (choice == null || choice == current) return;
    AppHaptics.medium();
    try {
      await GroupsService.setCurrency(widget.groupId, choice);
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn’t change currency', e);
    }
  }

  Future<void> _addFriendToGroup(List<AppUser> members) async {
    AppHaptics.light();
    final friends = await FriendsService.friends();
    if (!mounted) return;
    final memberIds = members.map((m) => m.id).toSet();
    final candidates = friends
        .where((f) => !memberIds.contains(f.otherUser.id))
        .toList();
    if (candidates.isEmpty) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('No friends to add'),
          content: const Text(
            'Everyone you’re friends with is already in this group.',
          ),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final picked = await showCupertinoModalPopup<AppUser>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Add friend to group'),
        actions: [
          for (final f in candidates)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(f.otherUser),
              child: Text(f.otherUser.displayName),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (picked == null) return;
    try {
      await GroupsService.addMember(widget.groupId, picked.id);
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn’t add member', e);
    }
  }

  Future<void> _removeMember(AppUser member, String? myId) async {
    AppHaptics.light();
    final isSelf = member.id == myId;
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(
          isSelf ? 'Leave this group?' : 'Remove ${member.displayName}?',
        ),
        message: const Text(
          'Existing expenses and settlements stay recorded; only membership changes.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(isSelf ? 'Leave Group' : 'Remove'),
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
    try {
      await GroupsService.removeMember(widget.groupId, member.id);
      if (isSelf && mounted) {
        Navigator.of(context).pop(true);
        return;
      }
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn’t update membership', e);
    }
  }

  Future<void> _deleteGroup() async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Delete this group?'),
        message: const Text(
          'This permanently deletes all its expenses, splits, and settlements for everyone. This can’t be undone.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete Group'),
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
    setState(() => _busy = true);
    try {
      await GroupsService.deleteGroup(widget.groupId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _showError('Couldn’t delete group', e);
      }
    }
  }

  void _showError(String title, Object e) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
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

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Group Settings'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(() => Navigator.of(context).pop()),
          child: const Text('Done'),
        ),
      ),
      child: SafeArea(
        child: _busy
            ? const Center(child: CupertinoActivityIndicator())
            : FutureBuilder<
                (Group?, List<AppUser>, List<FriendRequest>, String?)
              >(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CupertinoActivityIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Couldn’t load: ${snapshot.error}'),
                    );
                  }
                  final (group, members, _, myId) = snapshot.data!;
                  final currency = group?.currency ?? 'PKR';

                  return ListView(
                    children: [
                      const SizedBox(height: 8),
                      Center(
                        child: GestureDetector(
                          onTap: _uploadingAvatar ? null : _pickGroupAvatar,
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              _uploadingAvatar
                                  ? const SizedBox(
                                      width: 76,
                                      height: 76,
                                      child: Center(
                                        child: CupertinoActivityIndicator(),
                                      ),
                                    )
                                  : UserAvatar(url: group?.avatarUrl, size: 76),
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: CupertinoColors.activeBlue.resolveFrom(
                                    context,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: CupertinoColors.systemBackground
                                        .resolveFrom(context),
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
                      ),
                      const SizedBox(height: 16),
                      CupertinoListSection.insetGrouped(
                        header: const Text('GROUP NAME'),
                        children: [
                          CupertinoTextField(
                            controller: _nameController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: const BoxDecoration(),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _saveName(),
                            onTapOutside: (_) => _saveName(),
                          ),
                        ],
                      ),
                      CupertinoListSection.insetGrouped(
                        header: const Text('CURRENCY'),
                        children: [
                          CupertinoListTile.notched(
                            title: const Text('Currency'),
                            additionalInfo: Text(currency),
                            trailing: const CupertinoListTileChevron(),
                            onTap: () => _pickCurrency(currency),
                          ),
                        ],
                      ),
                      CupertinoListSection.insetGrouped(
                        header: const Text('MEMBERS'),
                        children: [
                          for (final m in members)
                            CupertinoListTile.notched(
                              title: Text(m.displayName),
                              subtitle: m.id == myId ? const Text('You') : null,
                              trailing: Icon(
                                CupertinoIcons.minus_circle,
                                color: CupertinoColors.systemRed.resolveFrom(
                                  context,
                                ),
                              ),
                              onTap: () => _removeMember(m, myId),
                            ),
                          CupertinoListTile.notched(
                            leading: const Icon(CupertinoIcons.person_add),
                            title: const Text('Add Friend to Group'),
                            onTap: () => _addFriendToGroup(members),
                          ),
                        ],
                      ),
                      CupertinoListSection.insetGrouped(
                        header: const Text('DANGER ZONE'),
                        children: [
                          CupertinoListTile.notched(
                            title: Text(
                              'Delete Group',
                              style: TextStyle(
                                color: CupertinoColors.systemRed.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                            onTap: _deleteGroup,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
