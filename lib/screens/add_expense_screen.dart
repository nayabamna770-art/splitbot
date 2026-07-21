import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/category_icons.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/expenses_service.dart';
import '../services/groups_service.dart';
import '../services/receipt_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.groupId,
    this.currency = 'PKR',
    this.expenseId,
  });

  final String groupId;
  final String currency;
  final String? expenseId;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _descriptionController = TextEditingController();
  final _totalController = TextEditingController();
  final _perPersonControllers = <String, TextEditingController>{};
  final _paymentControllers = <String, TextEditingController>{};

  List<AppUser> _members = [];
  String? _payerId;
  bool _multiplePayers = false;
  Set<String> _participantIds = {};
  SplitStrategy _strategy = SplitStrategy.equal;
  ExpenseCategory _category = ExpenseCategory.general;
  String? _receiptUrl;

  bool _loading = true;
  bool _submitting = false;
  bool _uploadingReceipt = false;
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
    for (final c in _paymentControllers.values) {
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
        final expense = await ExpensesService.getExpense(widget.expenseId!);
        if (expense == null) throw StateError('Expense not found.');
        _descriptionController.text = expense.description;
        _totalController.text = expense.totalAmount.toString();
        payerId = expense.payerId;
        strategy = expense.splitStrategy;
        participantIds = expense.splits.map((s) => s.userId).toSet();
        _category = ExpenseCategoryJson.fromWire(expense.category);
        _receiptUrl = expense.receiptUrl;
        if (expense.payments.length > 1) {
          _multiplePayers = true;
          for (final p in expense.payments) {
            _paymentControllerFor(p.userId).text = p.amountPaid.toString();
          }
        }
        for (final split in expense.splits) {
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
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  TextEditingController _perPersonControllerFor(String userId) {
    return _perPersonControllers.putIfAbsent(
      userId,
      () => TextEditingController(),
    );
  }

  TextEditingController _paymentControllerFor(String userId) {
    return _paymentControllers.putIfAbsent(userId, () => TextEditingController());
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
    if (_participantIds.isEmpty) {
      setState(() => _error = 'Select at least one participant.');
      return;
    }

    final Map<String, Decimal> payments;
    if (_multiplePayers) {
      final entered = <String, Decimal>{};
      for (final m in _members) {
        final v = _decimalOrNull(_paymentControllerFor(m.id).text);
        if (v != null && v > Decimal.zero) entered[m.id] = v;
      }
      final sum = entered.values.fold(Decimal.zero, (a, b) => a + b);
      if (entered.isEmpty) {
        setState(() => _error = 'Enter how much at least one person paid.');
        return;
      }
      if (sum != total) {
        setState(() => _error = 'Payments sum to $sum, expected $total.');
        return;
      }
      payments = entered;
    } else {
      if (_payerId == null) {
        setState(() => _error = 'Choose who paid.');
        return;
      }
      payments = {_payerId!: total};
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
            setState(
              () => _error = 'Exact amounts sum to $sum, expected $total.',
            );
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
        await ExpensesService.updateExpense(
          expenseId: widget.expenseId!,
          groupId: widget.groupId,
          payments: payments,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal ||
                  _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: _category.wireValue,
          receiptUrl: _receiptUrl,
        );
      } else {
        await ExpensesService.createExpense(
          groupId: widget.groupId,
          payments: payments,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal ||
                  _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: _category.wireValue,
          receiptUrl: _receiptUrl,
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
      backgroundColor: AppTheme.screenBackground.resolveFrom(context),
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
                child: const Text(
                  'Save',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
      ),
      child: _loading
          ? const Center(child: CupertinoActivityIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppTheme.space24),
                children: [
                  ErrorBanner(message: _error),
                  CupertinoListSection.insetGrouped(
                    children: [
                      CupertinoTextFormFieldRow(
                        controller: _descriptionController,
                        placeholder: 'Description',
                        style: AppTheme.body,
                      ),
                      CupertinoTextFormFieldRow(
                        controller: _totalController,
                        prefix: Text(widget.currency, style: AppTheme.caption),
                        placeholder: 'Total amount',
                        style: AppTheme.bodyEmphasized.copyWith(fontSize: 22),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    children: [
                      CupertinoListTile.notched(
                        leading: Icon(
                          iconForCategory(_category.wireValue),
                          color: AppTheme.primary.resolveFrom(context),
                        ),
                        title: Text('Category', style: AppTheme.body),
                        additionalInfo: Text(_category.label, style: AppTheme.caption),
                        trailing: const CupertinoListTileChevron(),
                        onTap: _pickCategory,
                      ),
                      CupertinoListTile.notched(
                        leading: Icon(
                          CupertinoIcons.camera,
                          color: AppTheme.primary.resolveFrom(context),
                        ),
                        title: Text(
                          _receiptUrl == null
                              ? 'Add Receipt Photo'
                              : 'Receipt Attached',
                          style: AppTheme.body,
                        ),
                        trailing: _uploadingReceipt
                            ? const CupertinoActivityIndicator()
                            : _receiptUrl != null
                            ? CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () =>
                                    setState(() => _receiptUrl = null),
                                child: Text(
                                  'Remove',
                                  style: TextStyle(
                                    color: AppTheme.danger.resolveFrom(context),
                                  ),
                                ),
                              )
                            : const CupertinoListTileChevron(),
                        onTap: _uploadingReceipt ? null : _pickReceipt,
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: Text('PAID BY', style: AppTheme.headline),
                    footer: _multiplePayers
                        ? Text(_paidByFooter(), style: AppTheme.caption)
                        : null,
                    children: [
                      SpringDisclosurePanel(
                        isExpanded: _multiplePayers,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final m in _members) _paymentRow(m),
                          ],
                        ),
                      ),
                      SpringDisclosurePanel(
                        isExpanded: !_multiplePayers,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final m in _members)
                              CupertinoListTile.notched(
                                title: Text(m.displayName, style: AppTheme.body),
                                trailing: _payerId == m.id
                                    ? Icon(
                                        CupertinoIcons.check_mark_circled_solid,
                                        color: AppTheme.primary.resolveFrom(context),
                                      )
                                    : null,
                                onTap: () => setState(() {
                                  AppHaptics.selection();
                                  _payerId = m.id;
                                }),
                              ),
                          ],
                        ),
                      ),
                      CupertinoListTile.notched(
                        title: Text(
                          _multiplePayers
                              ? 'One person paid'
                              : 'Split payment between people',
                          style: TextStyle(
                            color: AppTheme.primary.resolveFrom(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        onTap: () => setState(() {
                          AppHaptics.selection();
                          _multiplePayers = !_multiplePayers;
                        }),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: Text('SPLIT STRATEGY', style: AppTheme.headline),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.space12,
                          vertical: AppTheme.space12,
                        ),
                        child: CupertinoSlidingSegmentedControl<SplitStrategy>(
                          groupValue: _strategy,
                          children: {
                            for (final s in SplitStrategy.values)
                              s: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 6,
                                ),
                                child: Text(
                                  s.shortLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12),
                                ),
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
                    header: Text('PARTICIPANTS', style: AppTheme.headline),
                    footer: Text(_footerFor(_strategy), style: AppTheme.caption),
                    children: [
                      for (final m in _members) _participantRow(context, m),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _pickCategory() async {
    AppHaptics.light();
    final choice = await CupertinoSpringBottomSheet.show<ExpenseCategory>(
      context,
      title: 'Category',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in ExpenseCategory.values)
            CupertinoListTile.notched(
              leading: Icon(iconForCategory(c.wireValue), size: 18),
              title: Text(c.label, style: AppTheme.body),
              onTap: () => Navigator.of(context).pop(c),
            ),
        ],
      ),
    );
    if (choice != null) setState(() => _category = choice);
  }

  Future<void> _pickReceipt() async {
    AppHaptics.light();
    final source = await CupertinoSpringBottomSheet.show<ImageSource>(
      context,
      title: 'Receipt Source',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoListTile.notched(
            leading: const Icon(CupertinoIcons.camera),
            title: const Text('Take Photo'),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          CupertinoListTile.notched(
            leading: const Icon(CupertinoIcons.photo),
            title: const Text('Choose from Library'),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 82,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingReceipt = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : 'jpg';
      final url = await ReceiptService.upload(
        groupId: widget.groupId,
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      if (mounted) setState(() => _receiptUrl = url);
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn\u2019t upload receipt: $e');
    } finally {
      if (mounted) setState(() => _uploadingReceipt = false);
    }
  }

  String _footerFor(SplitStrategy s) => switch (s) {
    SplitStrategy.equal => 'Split evenly among the checked participants.',
    SplitStrategy.exact =>
      'Enter each person\u2019s exact amount \u2014 must sum to the total.',
    SplitStrategy.percent =>
      'Enter each person\u2019s percentage \u2014 must sum to 100.',
    SplitStrategy.shares =>
      'Enter each person\u2019s weighted share (e.g. 1, 1, 2).',
    SplitStrategy.adjustment =>
      'Enter each person\u2019s +/- adjustment from an equal split.',
  };

  String _paidByFooter() {
    final total = _decimalOrNull(_totalController.text);
    var sum = Decimal.zero;
    for (final m in _members) {
      sum += _decimalOrNull(_paymentControllerFor(m.id).text) ?? Decimal.zero;
    }
    return total == null
        ? 'Enter how much each person paid.'
        : 'Payments total $sum of $total.';
  }

  Widget _paymentRow(AppUser m) {
    return CupertinoListTile.notched(
      title: Text(m.displayName, style: AppTheme.body),
      trailing: SizedBox(
        width: 90,
        child: CupertinoTextField(
          controller: _paymentControllerFor(m.id),
          placeholder: '0.00',
          textAlign: TextAlign.right,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
      ),
    );
  }

  Widget _participantRow(BuildContext context, AppUser m) {
    final selected = _participantIds.contains(m.id);
    if (_strategy == SplitStrategy.equal) {
      return CupertinoListTile.notched(
        leading: UserAvatar(url: null, name: m.displayName, size: 32),
        title: Text(m.displayName, style: AppTheme.body),
        trailing: selected
            ? Icon(
                CupertinoIcons.check_mark_circled_solid,
                color: AppTheme.primary.resolveFrom(context),
              )
            : Icon(
                CupertinoIcons.circle,
                color: AppTheme.textTertiary.resolveFrom(context),
              ),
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
    if (!_participantIds.contains(m.id)) _participantIds.add(m.id);
    return CupertinoListTile.notched(
      leading: UserAvatar(url: null, name: m.displayName, size: 32),
      title: Text(m.displayName, style: AppTheme.body),
      trailing: SizedBox(
        width: 90,
        child: CupertinoTextField(
          controller: _perPersonControllerFor(m.id),
          placeholder: _strategy == SplitStrategy.percent ? '%' : '0.00',
          textAlign: TextAlign.right,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
        ),
      ),
    );
  }
}