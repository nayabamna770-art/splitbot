import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../widgets/widgets.dart';

/// New Group (Splitwise-style, per owner's request): name + pick members
/// from your accepted friends — no open/UUID-based joining. RLS backs this
/// up regardless of what the UI allows (backend/migrations/004_friends.sql).
class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _nameController = TextEditingController();
  Future<List<FriendRequest>>? _friends;
  final _selected = <String>{};
  bool _creating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _friends = FriendsService.friends();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    AppHaptics.light();
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a group name.');
      return;
    }
    setState(() {
      _error = null;
      _creating = true;
    });
    try {
      await GroupsService.createGroup(name, friendUserIds: _selected.toList());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('New Group'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(() => Navigator.of(context).pop(false)),
          child: const Text('Cancel'),
        ),
        trailing: _creating
            ? const CupertinoActivityIndicator()
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _create,
                child: const Text('Create'),
              ),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: ErrorBanner(message: _error),
            ),
            CupertinoListSection.insetGrouped(
              children: [
                CupertinoTextFormFieldRow(
                  controller: _nameController,
                  placeholder: 'Group name',
                  autofocus: true,
                ),
              ],
            ),
            FutureBuilder<List<FriendRequest>>(
              future: _friends,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return CupertinoListSection.insetGrouped(
                    header: const Text('ADD FRIENDS'),
                    children: const [
                      CupertinoListTile.notched(
                        title: Center(child: CupertinoActivityIndicator()),
                      ),
                    ],
                  );
                }
                final friends = snapshot.data ?? [];
                if (friends.isEmpty) {
                  return CupertinoListSection.insetGrouped(
                    header: const Text('ADD FRIENDS'),
                    footer: const Text(
                      'Only your accepted friends can be added to a group. Go to the Friends tab to send a request first.',
                    ),
                    children: const [
                      CupertinoListTile.notched(
                        title: Text('No friends yet.'),
                      ),
                    ],
                  );
                }
                return CupertinoListSection.insetGrouped(
                  header: const Text('ADD FRIENDS'),
                  footer: const Text(
                    'Only your accepted friends can be added to a group. Go to the Friends tab to send a request first.',
                  ),
                  children: [
                    for (final f in friends)
                      CupertinoListTile.notched(
                        title: Text(f.otherUser.displayName),
                        trailing: _selected.contains(f.otherUser.id)
                            ? const Icon(
                                CupertinoIcons.check_mark_circled_solid,
                                color: CupertinoColors.activeBlue,
                              )
                            : const Icon(CupertinoIcons.circle),
                        onTap: () => setState(() {
                          AppHaptics.selection();
                          if (_selected.contains(f.otherUser.id)) {
                            _selected.remove(f.otherUser.id);
                          } else {
                            _selected.add(f.otherUser.id);
                          }
                        }),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
