import 'package:flutter/cupertino.dart';

/// Settle-up flow (PRD FR-7, FR-16): record a cash/UPI settlement between a
/// debtor and creditor. We only RECORD settlements — no money moves (PRD
/// non-goals). Pre-fills from the simplified-debt suggestions on the group
/// dashboard; confirmation via an iOS-style action sheet.
///
/// TODO(Phase 3): debtor/creditor/amount form, insert into `settlements`.
class SettleUpScreen extends StatelessWidget {
  const SettleUpScreen({super.key, this.groupId});

  /// Group the settlement belongs to.
  final String? groupId;

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('Settle Up')),
      child: Center(child: Text('Settle up — coming soon')),
    );
  }
}
