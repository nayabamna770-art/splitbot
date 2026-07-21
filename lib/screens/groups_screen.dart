import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/groups_service.dart';
import '../widgets/ui_helpers.dart';
import '../widgets/widgets.dart';
import 'create_group_screen.dart';
import 'group_dashboard_screen.dart';

/// Groups screen — redesigned with a vibrant header summary card, grid-style
/// group tiles, and polished interactive states.
///
/// HIG compliance:
///   • CupertinoSliverNavigationBar with large title (collapses on scroll).
///   • CupertinoSliverRefreshControl for pull-to-refresh.
///   • All tappable targets ≥ 44pt.
///   • Semantic labels on all interactive elements.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<Group>? _groups;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_groups == null && mounted) setState(() => _loading = true);

    try {
      final groups = await GroupsService.myGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups.where((g) => !g.isDirect).toList();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _createGroup() async {
    AppHaptics.light();
    final created = await Navigator.of(context, rootNavigator: true).push<bool>(
      CupertinoPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => const CreateGroupScreen(),
      ),
    );
    if (created == true && mounted) _load();
  }

  void _openGroup(Group group) {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => GroupDashboardScreen(
          groupId: group.id,
          groupName: group.groupName,
          currency: group.currency,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      child: CustomScrollView(
        slivers: [
          // ── Large-title navigation bar ──────────────────────────────────
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Groups'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _createGroup,
              child: Semantics(
                label: 'Create new group',
                button: true,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor(context).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    CupertinoIcons.add,
                    color: AppTheme.primaryColor(context),
                    size: 20,
                  ),
                ),
              ),
            ),
          ),

          // ── Pull-to-refresh ─────────────────────────────────────────────
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              await _load();
            },
          ),

          // ── Body ────────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                if (_loading && _groups == null) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(child: CupertinoActivityIndicator(radius: 14)),
                  );
                }
                if (_error != null && _groups == null) {
                  return EmptyState(
                    icon: CupertinoIcons.exclamationmark_triangle,
                    title: 'Couldn\u2019t load groups',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Retry',
                    onAction: _load,
                  );
                }
                final groups = _groups ?? [];
                if (groups.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.person_3,
                    title: 'No groups yet',
                    message: 'Create a group and start splitting expenses with your friends.',
                    actionLabel: 'New Group',
                    onAction: _createGroup,
                  );
                }

                return Column(
                  children: [
                    // ── Groups list ────────────────────────────────────────
                    const SizedBox(height: AppTheme.space8),
                    ...groups.asMap().entries.map(
                      (entry) => _GroupTile(
                        group: entry.value,
                        index: entry.key,
                        onTap: () => _openGroup(entry.value),
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),

                    // ── Create group CTA ───────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space16,
                        vertical: AppTheme.space8,
                      ),
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: _createGroup,
                        child: Container(
                          height: AppTheme.minTapTarget,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor(context).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            border: Border.all(
                              color: AppTheme.primaryColor(context).withValues(alpha: 0.20),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.add_circled,
                                size: 20,
                                color: AppTheme.primaryColor(context),
                              ),
                              const SizedBox(width: AppTheme.space8),
                              Text(
                                'Create New Group',
                                style: TextStyle(
                                  color: AppTheme.primaryColor(context),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: AppTheme.space32)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _GroupTile — rich card-style group row
// ─────────────────────────────────────────────────────────────────────────────
class _GroupTile extends StatefulWidget {
  const _GroupTile({
    required this.group,
    required this.onTap,
    required this.index,
  });

  final Group group;
  final VoidCallback onTap;
  final int index;

  @override
  State<_GroupTile> createState() => _GroupTileState();
}

class _GroupTileState extends State<_GroupTile>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppTheme.durationMedium +
          Duration(milliseconds: widget.index * 50),
    );
    _fadeIn = CurvedAnimation(parent: _controller, curve: AppTheme.curveEnter);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final tint = AppTheme.primaryColor(context);

    return FadeTransition(
      opacity: _fadeIn,
      child: Semantics(
        label: 'Group: ${widget.group.groupName}',
        button: true,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1.0,
            duration: AppTheme.durationInstant,
            curve: AppTheme.curveStandard,
            child: Container(
              margin: const EdgeInsets.symmetric(
                horizontal: AppTheme.space16,
                vertical: AppTheme.space4,
              ),
              padding: const EdgeInsets.all(AppTheme.space16),
              decoration: BoxDecoration(
                color: AppTheme.cardBackgroundColor(context),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF38383A)
                      : const Color(0xFFE5E5EA),
                  width: 0.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.shadowColor(context),
                    blurRadius: 16,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar with gradient ring
                  _GroupAvatar(
                    name: widget.group.groupName,
                    url: widget.group.avatarUrl,
                    size: 52,
                    tint: tint,
                  ),

                  const SizedBox(width: AppTheme.space14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.group.groupName,
                          style: AppTheme.bodyEmphasized.copyWith(
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.group.currency,
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.textTertiary.resolveFrom(context),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 16,
                    color: AppTheme.textTertiary.resolveFrom(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Convenience spacing constant
extension _Space on AppTheme {
  static const double space14 = 14;
}

// ─────────────────────────────────────────────────────────────────────────────
// _GroupAvatar — avatar with gradient ring indicator
// ─────────────────────────────────────────────────────────────────────────────
class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar({
    required this.name,
    required this.url,
    required this.size,
    required this.tint,
  });

  final String name;
  final String? url;
  final double size;
  final Color tint;

  String get _initials {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final first = words.first[0];
    final last = words.length > 1 ? words.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppTheme.primaryGradient(context),
      ),
      padding: const EdgeInsets.all(2.5),
      child: ClipOval(
        child: (url == null || url!.isEmpty)
            ? Container(
                color: tint.withValues(alpha: 0.18),
                alignment: Alignment.center,
                child: Text(
                  _initials,
                  style: TextStyle(
                    fontSize: size * 0.30,
                    fontWeight: FontWeight.w700,
                    color: tint,
                    letterSpacing: -0.5,
                  ),
                ),
              )
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: tint.withValues(alpha: 0.18),
                  alignment: Alignment.center,
                  child: Text(
                    _initials,
                    style: TextStyle(
                      fontSize: size * 0.30,
                      fontWeight: FontWeight.w700,
                      color: tint,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
