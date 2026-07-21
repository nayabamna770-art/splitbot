import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/groups_service.dart';
import '../services/supabase_service.dart';
import '../widgets/widgets.dart';

class SettleUpScreen extends StatefulWidget {
  const SettleUpScreen({
    super.key,
    required this.groupId,
    this.currency = 'PKR',
    this.prefillDebtorId,
    this.prefillCreditorId,
    this.prefillAmount,
  });

  final String groupId;
  final String currency;
  final String? prefillDebtorId;
  final String? prefillCreditorId;
  final Decimal? prefillAmount;

  @override
  State<SettleUpScreen> createState() => _SettleUpScreenState();
}

class _SettleUpScreenState extends State<SettleUpScreen> {
  late final _amountController = TextEditingController(
    text: widget.prefillAmount?.toString() ?? '',
  );

  List<AppUser> _members = [];
  String? _debtorId;
  String? _creditorId;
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
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final members = await GroupsService.members(widget.groupId);
      if (!mounted) return;
      setState(() {
        _members = members;
        _debtorId =
            widget.prefillDebtorId ??
            (members.isNotEmpty ? members.first.id : null);
        _creditorId =
            widget.prefillCreditorId ??
            (members.length > 1 ? members[1].id : members.firstOrNull?.id);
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

  Future<void> _submit() async {
    setState(() => _error = null);

    Decimal? amount;
    try {
      amount = Decimal.parse(_amountController.text.trim());
    } catch (_) {
      amount = null;
    }
    if (amount == null || amount <= Decimal.zero) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    if (_debtorId == null || _creditorId == null) {
      setState(() => _error = 'Choose who paid whom.');
      return;
    }
    if (_debtorId == _creditorId) {
      setState(() => _error = 'Debtor and creditor must be different people.');
      return;
    }

    setState(() => _submitting = true);
    try {
      await SupabaseService.client.functions.invoke(
        'create-settlement',
        body: {
          'groupId': widget.groupId,
          'debtorId': _debtorId!,
          'creditorId': _creditorId!,
          'amount': amount.toDouble(),
        },
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickMember(
    String title,
    String? current,
    void Function(String) onPicked,
  ) async {
    AppHaptics.light();
    final picked = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final m in _members)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(m.id),
              child: Text(m.displayName),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (picked != null) {
      AppHaptics.selection();
      setState(() => onPicked(picked));
    }
  }

  String _nameOf(String? id) => _members
      .firstWhere(
        (m) => m.id == id,
        orElse: () => const AppUser(id: '', displayName: '\u2014'),
      )
      .displayName;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.screenBackground.resolveFrom(context),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Settle Up'),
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
                  'Record',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
      ),
      child: _loading
          ? const Center(child: CupertinoActivityIndicator())
          : SafeArea(
              child: ListView(
                children: [
                  ErrorBanner(message: _error),
                  const SizedBox(height: AppTheme.space8),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.success
                            .resolveFrom(context)
                            .withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        CupertinoIcons.checkmark_seal_fill,
                        size: 32,
                        color: AppTheme.success.resolveFrom(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.space20),
                  CupertinoListSection.insetGrouped(
                    footer: Text(
                      'Records that a payment happened \u2014 SplitBot never moves money.',
                      style: AppTheme.caption,
                    ),
                    children: [
                      CupertinoListTile.notched(
                        title: Text('Paid by', style: AppTheme.body),
                        additionalInfo: Text(_nameOf(_debtorId), style: AppTheme.bodyEmphasized),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => _pickMember(
                          'Who paid?',
                          _debtorId,
                          (id) => _debtorId = id,
                        ),
                      ),
                      CupertinoListTile.notched(
                        title: Text('Paid to', style: AppTheme.body),
                        additionalInfo: Text(_nameOf(_creditorId), style: AppTheme.bodyEmphasized),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => _pickMember(
                          'Who received it?',
                          _creditorId,
                          (id) => _creditorId = id,
                        ),
                      ),
                      CupertinoTextFormFieldRow(
                        controller: _amountController,
                        prefix: Text(widget.currency, style: AppTheme.caption),
                        placeholder: 'Amount',
                        style: AppTheme.bodyEmphasized.copyWith(fontSize: 20),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}