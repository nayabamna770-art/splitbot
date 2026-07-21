import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/avatar_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/ui_helpers.dart';
import '../widgets/widgets.dart';

const _currencies = ['PKR', 'USD', 'EUR', 'GBP', 'INR', 'AED', 'SAR'];

/// Simple data holder to avoid Dart 3 record types.
class GroupSettingsData {
  final Group? group;
  final List<AppUser> members;
  final List<FriendRequest> friendRequests;
  final String? myId;

  GroupSettingsData({
    required this.group,
    required this.members,
    required this.friendRequests,
    required this.myId,
  });
}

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
  late final TextEditingController _nameController = TextEditingController(
    text: widget.groupName,
  );
  Future<GroupSettingsData>? _data;
  bool _busy = false;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _load() {
    if (!mounted) return;
    setState(() => _data = _fetch());
  }

  Future<GroupSettingsData> _fetch() async {
    final myGroups = await GroupsService.myGroups();
    final members = await GroupsService.members(widget.groupId);
    final friends = await FriendsService.friends();
    final myId = await UserService.currentPublicUserId();

    Group? group;
    for (final g in myGroups) {
      if (g.id == widget.groupId) {
        group = g;
        break;
      }
    }

    return GroupSettingsData(
      group: group,
      members: members,
      friendRequests: friends,
      myId: myId,
    );
  }

  Future<void> _pickGroupAvatar() async {
    AppHaptics.light();
    final source = await showCupertinoModalPopup<ImageSource>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Update group photo'),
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
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
      await AvatarService.uploadForGroup(
        groupId: widget.groupId,
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn\u2019t update group photo', e);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || name == widget.groupName) return;
    AppHaptics.light();
    try {
      await GroupsService.renameGroup(widget.groupId, name);
      _load();
    } catch (e) {
      if (mounted) _showError('Couldn\u2019t rename group', e);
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
              child: Text(c == current ? '$c \u2713' : c),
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
      if (mounted) _showError('Couldn\u2019t change currency', e);
    }
  }

  Future<void> _addFriendToGroup(List<AppUser> members) async {
    AppHaptics.light();
    final friends = await FriendsService.friends();
    if (!mounted) return;
    final memberIds = members.map((m) => m.id).toSet();
    final candidates =
        friends.where((f) => !memberIds.contains(f.otherUser.id)).toList();
    if (candidates.isEmpty) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => const CupertinoAlertDialog(
          title: Text('No friends to add'),
          content: Text(
            'Everyone you\u2019re friends with is already in this group.',
          ),
          actions: [
            CupertinoDialogAction(isDefaultAction: true, child: Text('OK')),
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
      if (mounted) _showError('Couldn\u2019t add member', e);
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
      if (mounted) _showError('Couldn\u2019t update membership', e);
    }
  }

  Future<void> _deleteGroup() async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Delete this group?'),
        message: const Text(
          'This permanently deletes all its expenses, splits, and settlements for everyone. This can\u2019t be undone.',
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
        _showError('Couldn\u2019t delete group', e);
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
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Group Settings'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(() => Navigator.of(context).pop()),
          child: const Text('Done'),
        ),
      ),
      child: SafeArea(
        child: _busy
            ? const Center(child: CupertinoActivityIndicator())
            : FutureBuilder<GroupSettingsData>(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CupertinoActivityIndicator());
                  }
                  if (snapshot.hasError) {
                    return EmptyState(
                      icon: CupertinoIcons.exclamationmark_triangle,
                      title: 'Couldn\u2019t load settings',
                      message: 'Check your connection and try again.',
                      actionLabel: 'Retry',
                      onAction: _load,
                    );
                  }

                  final data = snapshot.data!;
                  final group = data.group;
                  final members = data.members;
                  final myId = data.myId;
                  final currency = group?.currency ?? 'PKR';
                  final displayName = group?.groupName ?? widget.groupName;

                  return Stack(
                    children: [
                      CupertinoScrollbar(
                        thumbVisibility: true,
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 120),
                          children: [
                            const SizedBox(height: AppTheme.space16),
                            Center(
                              child: Column(
                                children: [
                                  AvatarCard(
                                    url: group?.avatarUrl,
                                    name: displayName,
                                    loading: _uploadingAvatar,
                                    onTap: _pickGroupAvatar,
                                  ),
                                  const SizedBox(height: AppTheme.space12),
                                  Text(displayName, style: AppTheme.bodyEmphasized),
                                  const SizedBox(height: AppTheme.space4),
                                  Text(
                                    '${members.length} members',
                                    style: AppTheme.caption,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppTheme.space24),

                            SectionCard(
                              header: 'GROUP NAME',
                              child: CupertinoTextField(
                                controller: _nameController,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTheme.space12,
                                  vertical: AppTheme.space12,
                                ),
                                style: AppTheme.body,
                                decoration: BoxDecoration(
                                  color: CupertinoColors.systemGrey6.resolveFrom(context),
                                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                                ),
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _saveName(),
                                onTapOutside: (_) => _saveName(),
                              ),
                            ),

                            SectionCard(
                              header: 'CURRENCY',
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => _pickCurrency(currency),
                                child: SizedBox(
                                  height: AppTheme.minTapTarget,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text('Group currency', style: AppTheme.body),
                                      ),
                                      Text(currency, style: AppTheme.bodyEmphasized),
                                      const SizedBox(width: AppTheme.space8),
                                      Icon(
                                        CupertinoIcons.chevron_forward,
                                        size: 18,
                                        color: AppTheme.textTertiary.resolveFrom(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            SectionCard(
                              header: 'MEMBERS',
                              child: Column(
                                children: [
                                  for (var i = 0; i < members.length; i++) ...[
                                    MemberRow(
                                      name: members[i].displayName,
                                      avatarUrl: members[i].avatarUrl,
                                      subtitle: members[i].id == myId ? 'You' : null,
                                      trailing: Icon(
                                        CupertinoIcons.minus_circle,
                                        color: AppTheme.dangerColor(context),
                                      ),
                                      onTap: () => _removeMember(members[i], myId),
                                      semanticLabel:
                                          '${members[i].displayName}, double tap to remove',
                                    ),
                                    if (i < members.length - 1)
                                      const CupertinoSeparator(indent: 52),
                                  ],
                                  const CupertinoSeparator(indent: 52),
                                  CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppTheme.space8,
                                    ),
                                    onPressed: () => _addFriendToGroup(members),
                                    child: SizedBox(
                                      height: AppTheme.minTapTarget,
                                      child: Row(
                                        children: [
                                          Icon(
                                            CupertinoIcons.person_add,
                                            color: AppTheme.primaryColor(context),
                                          ),
                                          const SizedBox(width: AppTheme.space12),
                                          Text(
                                            'Add Friend to Group',
                                            style: TextStyle(
                                              color: AppTheme.primaryColor(context),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            SectionCard(
                              header: 'DANGER ZONE',
                              child: CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppTheme.space8,
                                ),
                                onPressed: _deleteGroup,
                                child: SizedBox(
                                  height: AppTheme.minTapTarget,
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.trash,
                                        color: AppTheme.dangerColor(context),
                                      ),
                                      const SizedBox(width: AppTheme.space12),
                                      Text(
                                        'Delete Group',
                                        style: TextStyle(
                                          color: AppTheme.dangerColor(context),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: AppTheme.space32),
                          ],
                        ),
                      ),

                      Positioned(
                        right: AppTheme.space24,
                        bottom: AppTheme.space24,
                        child: FloatingActionButtonCupertino(
                          semanticLabel: 'Add member to group',
                          onPressed: () => _addFriendToGroup(members),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
