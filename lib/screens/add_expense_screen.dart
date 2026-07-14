import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

/// Add / edit expense (PRD FR-1..FR-3, FR-16): amount, description, payer,
/// participants, and split strategy. Supports all five strategies — EQUAL,
/// EXACT, PERCENT, SHARES, ADJUSTMENT — with the same validation rules as
/// the backend split engine (ARCHITECTURE.md §4); the backend is the source
/// of truth (it recomputes and rejects on mismatch), this UI just tries to
/// catch mistakes before the round-trip.
class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({super.key, required this.groupId, this.expenseId});

  final String groupId;

  /// Non-null when editing an existing expense.
  final String? expenseId;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _descriptionController = TextEditingController();
  final _totalController = TextEditingController();
  final _perPersonControllers = <String, TextEditingController>{};

  List<AppUser> _members = [];
  String? _payerId;
  Set<String> _participantIds = {};
  SplitStrategy _strategy = SplitStrategy.equal;

  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _totalController.dispose();
    for (final c in _perPersonControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final members = await GroupsService.members(widget.groupId);
      String? payerId = await UserService.currentPublicUserId();
      var participantIds = members.map((m) => m.id).toSet();
      var strategy = SplitStrategy.equal;

      if (widget.expenseId != null) {
        final expense = await ApiService.getExpense(widget.expenseId!);
        _descriptionController.text = expense.description;
        _totalController.text = expense.totalAmount.toString();
        payerId = expense.payerId;
        strategy = expense.splitStrategy;
        participantIds = expense.splits.map((s) => s.userId).toSet();
        for (final split in expense.splits) {
          // ADJUSTMENT's per-person value isn't recoverable from the
          // response alone (it's folded into calculated_amount_owed along
          // with the base share) — left blank; the backend still validates
          // on save regardless of what the user retypes here.
          final prefill = switch (strategy) {
            SplitStrategy.exact => split.calculatedAmountOwed.toString(),
            SplitStrategy.percent || SplitStrategy.shares =>
              (split.shareCoefficient ?? Decimal.zero).toString(),
            SplitStrategy.adjustment || SplitStrategy.equal => '',
          };
          _perPersonControllerFor(split.userId).text = prefill;
        }
      }

      if (!mounted) return;
      setState(() {
        _members = members;
        _payerId = payerId ?? (members.isNotEmpty ? members.first.id : null);
        _participantIds = participantIds;
        _strategy = strategy;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = '$e'; _loading = false; });
    }
  }

  TextEditingController _perPersonControllerFor(String userId) {
    return _perPersonControllers.putIfAbsent(userId, () => TextEditingController());
  }

  Decimal? _decimalOrNull(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    try {
      return Decimal.parse(t);
    } catch (_) {
      return null;
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);

    final total = _decimalOrNull(_totalController.text);
    if (total == null || total <= Decimal.zero) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      setState(() => _error = 'Enter a description.');
      return;
    }
    if (_payerId == null) {
      setState(() => _error = 'Choose who paid.');
      return;
    }
    if (_participantIds.isEmpty) {
      setState(() => _error = 'Select at least one participant.');
      return;
    }

    Map<String, Decimal>? amounts;
    Map<String, Decimal>? percentages;
    Map<String, Decimal>? shares;
    Map<String, Decimal>? adjustments;

    if (_strategy != SplitStrategy.equal) {
      final values = <String, Decimal>{};
      for (final id in _participantIds) {
        final v = _decimalOrNull(_perPersonControllerFor(id).text);
        if (v == null) {
          setState(() => _error = 'Fill in a value for every participant.');
          return;
        }
        values[id] = v;
      }
      switch (_strategy) {
        case SplitStrategy.exact:
          amounts = values;
          final sum = values.values.fold(Decimal.zero, (a, b) => a + b);
          if (sum != total) {
            setState(() => _error = 'Exact amounts sum to $sum, expected $total.');
            return;
          }
        case SplitStrategy.percent:
          percentages = values;
          final sum = values.values.fold(Decimal.zero, (a, b) => a + b);
          if (sum != Decimal.fromInt(100)) {
            setState(() => _error = 'Percentages sum to $sum, expected 100.');
            return;
          }
        case SplitStrategy.shares:
          shares = values;
        case SplitStrategy.adjustment:
          adjustments = values;
        case SplitStrategy.equal:
          break;
      }
    }

    setState(() => _submitting = true);
    try {
      if (widget.expenseId != null) {
        await ApiService.updateExpense(
          expenseId: widget.expenseId!,
          groupId: widget.groupId,
          payerId: _payerId!,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal || _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
        );
      } else {
        await ApiService.createExpense(
          groupId: widget.groupId,
          payerId: _payerId!,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal || _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(context),
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.expenseId == null ? 'Add Expense' : 'Edit Expense'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(() => Navigator.of(context).pop()),
          child: const Text('Cancel'),
        ),
        trailing: _submitting
            ? const CupertinoActivityIndicator()
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: haptic(_submit),
                child: const Text('Save'),
              ),
      ),
      child: _loading
          ? const Center(child: CupertinoActivityIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  ErrorBanner(message: _error),
                  CupertinoListSection.insetGrouped(
                    children: [
                      CupertinoTextFormFieldRow(
                        controller: _descriptionController,
                        placeholder: 'Description',
                      ),
                      CupertinoTextFormFieldRow(
                        controller: _totalController,
                        placeholder: 'Total amount',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('PAID BY'),
                    children: [
                      for (final m in _members)
                        CupertinoListTile.notched(
                          title: Text(m.displayName),
                          trailing: _payerId == m.id
                              ? const Icon(CupertinoIcons.check_mark, color: CupertinoColors.activeBlue)
                              : null,
                          onTap: () => setState(() {
                            AppHaptics.selection();
                            _payerId = m.id;
                          }),
                        ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('SPLIT STRATEGY'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: CupertinoSlidingSegmentedControl<SplitStrategy>(
                          groupValue: _strategy,
                          children: {
                            for (final s in SplitStrategy.values)
                              s: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(s.label, style: const TextStyle(fontSize: 13)),
                              ),
                          },
                          onValueChanged: (s) {
                            if (s != null) {
                              AppHaptics.selection();
                              setState(() => _strategy = s);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('PARTICIPANTS'),
                    footer: Text(_footerFor(_strategy)),
                    children: [
                      for (final m in _members)
                        _participantRow(context, m),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  String _footerFor(SplitStrategy s) => switch (s) {
    SplitStrategy.equal => 'Split evenly among the checked participants.',
    SplitStrategy.exact => 'Enter each person’s exact amount — must sum to the total.',
    SplitStrategy.percent => 'Enter each person’s percentage — must sum to 100.',
    SplitStrategy.shares => 'Enter each person’s weighted share (e.g. 1, 1, 2).',
    SplitStrategy.adjustment => 'Enter each person’s +/- adjustment from an equal split.',
  };

  Widget _participantRow(BuildContext context, AppUser m) {
    final selected = _participantIds.contains(m.id);
    if (_strategy == SplitStrategy.equal) {
      return CupertinoListTile.notched(
        title: Text(m.displayName),
        trailing: selected
            ? const Icon(CupertinoIcons.check_mark_circled_solid, color: CupertinoColors.activeBlue)
            : const Icon(CupertinoIcons.circle),
        onTap: () => setState(() {
          AppHaptics.selection();
          if (selected) {
            _participantIds.remove(m.id);
          } else {
            _participantIds.add(m.id);
          }
        }),
      );
    }
    // Every non-EQUAL strategy needs a value per participant, so presence in
    // the map (not a checkbox) determines participation: typing a value
    // implicitly includes them.
    if (!_participantIds.contains(m.id)) _participantIds.add(m.id);
    return CupertinoListTile.notched(
      title: Text(m.displayName),
      trailing: SizedBox(
        width: 90,
        child: CupertinoTextField(
          controller: _perPersonControllerFor(m.id),
          placeholder: _strategy == SplitStrategy.percent ? '%' : '0.00',
          textAlign: TextAlign.right,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        ),
      ),
    );
  }
}
