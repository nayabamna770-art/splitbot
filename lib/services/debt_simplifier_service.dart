import 'package:decimal/decimal.dart';

/// Greedy debt simplification: match debtors with creditors to minimize
/// the number of transactions while settling all debts exactly.
///
/// Algorithm (Splitwise-style):
/// 1. Separate users into debtors (negative balance) and creditors (positive)
/// 2. Sort by absolute amount (largest first)
/// 3. Repeatedly find the largest debtor + largest creditor and settle
///    the minimum of their amounts, removing either from the pool
/// 4. Repeat until pools are empty
///
/// This is O(n log n) and guaranteed to produce a valid settlement with
/// at most n-1 transactions for n people (assuming a connected graph,
/// which it always is in a Splitwise-like system).
abstract final class DebtSimplifierService {
  static List<(String, String, Decimal)> simplifyDebts(
    Map<String, Decimal> balances,
  ) {
    final transfers = <(String, String, Decimal)>[];

    // Separate into debtors (negative) and creditors (positive)
    final debtors = <(String, Decimal)>[];
    final creditors = <(String, Decimal)>[];

    for (final entry in balances.entries) {
      if (entry.value < Decimal.zero) {
        debtors.add((entry.key, entry.value.abs()));
      } else if (entry.value > Decimal.zero) {
        creditors.add((entry.key, entry.value));
      }
    }

    // Sort by amount (largest first) for greedy matching
    debtors.sort((a, b) => b.$2.compareTo(a.$2));
    creditors.sort((a, b) => b.$2.compareTo(a.$2));

    // Greedy settlement
    var di = 0;
    var ci = 0;

    while (di < debtors.length && ci < creditors.length) {
      final (debtor, debtAmount) = debtors[di];
      final (creditor, creditAmount) = creditors[ci];

      final settled = debtAmount < creditAmount ? debtAmount : creditAmount;
      transfers.add((debtor, creditor, settled));

      // Update amounts
      if (debtAmount == settled) {
        di++;
      } else {
        debtors[di] = (debtor, debtAmount - settled);
      }

      if (creditAmount == settled) {
        ci++;
      } else {
        creditors[ci] = (creditor, creditAmount - settled);
      }
    }

    return transfers;
  }
}
