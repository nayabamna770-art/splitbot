import 'package:decimal/decimal.dart';

import '../core/api_logger.dart';
import '../models/models.dart';
import 'debt_simplifier_service.dart';
import 'supabase_service.dart';

/// Direct Supabase queries for balances — no backend involved.
/// This is faster (single network round-trip instead of client→backend→db)
/// and leverages RLS for security (no need for backend layer).
abstract final class BalancesService {
  /// Net balance per person in a group, computed from expense splits,
  /// payments, and settlements. Uses the same accounting as the backend
  /// (payment_sum - split_sum + settlement_net), but queries Supabase
  /// directly instead of going through the backend API.
  static Future<GroupBalances> getBalances(String groupId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT balances',
      table: 'expenses, expense_splits, expense_payments, settlements',
      call: () async {
        final db = SupabaseService.client;
        final net = <String, Decimal>{};

        // Fetch all expense IDs for this group
        final expenses = await db
            .from('expenses')
            .select('id')
            .eq('group_id', groupId);

        if ((expenses as List).isEmpty) {
          // No expenses: only check settlements
          final settlements = await db
              .from('settlements')
              .select('debtor_id,creditor_id,amount')
              .eq('group_id', groupId);

          for (final s in settlements) {
            final amount = Decimal.parse(s['amount'].toString());
            final debtorId = s['debtor_id'] as String;
            final creditorId = s['creditor_id'] as String;
            net[debtorId] = (net[debtorId] ?? Decimal.zero) + amount;
            net[creditorId] = (net[creditorId] ?? Decimal.zero) - amount;
          }
        } else {
          final expenseIds =
              (expenses as List).map((e) => e['id'] as String).toList();

          // Fetch splits, payments, and settlements in parallel
          final splits = await db
              .from('expense_splits')
              .select('expense_id,user_id,calculated_amount_owed')
              .inFilter('expense_id', expenseIds);

          final payments = await db
              .from('expense_payments')
              .select('expense_id,user_id,amount_paid')
              .inFilter('expense_id', expenseIds);

          final settlements = await db
              .from('settlements')
              .select('debtor_id,creditor_id,amount')
              .eq('group_id', groupId);

          // Apply payments (credits to payers)
          for (final p in payments) {
            final uid = p['user_id'] as String;
            final amount = Decimal.parse(p['amount_paid'].toString());
            net[uid] = (net[uid] ?? Decimal.zero) + amount;
          }

          // Apply splits (debits to participants)
          for (final s in splits) {
            final uid = s['user_id'] as String;
            final amount = Decimal.parse(s['calculated_amount_owed'].toString());
            net[uid] = (net[uid] ?? Decimal.zero) - amount;
          }

          // Apply settlements
          for (final s in settlements) {
            final amount = Decimal.parse(s['amount'].toString());
            final debtorId = s['debtor_id'] as String;
            final creditorId = s['creditor_id'] as String;
            net[debtorId] = (net[debtorId] ?? Decimal.zero) + amount;
            net[creditorId] = (net[creditorId] ?? Decimal.zero) - amount;
          }
        }

        // Compute suggested settlements using debt simplifier
        final transfers = DebtSimplifierService.simplifyDebts(net);

        return GroupBalances(
          groupId: groupId,
          balances: net,
          suggestedSettlements: [
            for (final (debtor, creditor, amount) in transfers)
              SuggestedSettlement(
                debtorId: debtor,
                creditorId: creditor,
                amount: amount,
              )
          ],
        );
      },
    );
  }

  /// Net balance per friend, across all shared groups.
  /// Multi-payer allocation: each ower's debt is split proportionally
  /// across payers based on how much each fronted (Splitwise algorithm).
  static Future<FriendBalances> getFriendBalances(String userId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT friend balances',
      table: 'expenses, expense_splits, expense_payments',
      call: () async {
        final db = SupabaseService.client;
        final net = <String, Decimal>{};

        // Find all groups this user is in
        final memberships = await db
            .from('group_memberships')
            .select('group_id')
            .eq('user_id', userId);

        if ((memberships as List).isEmpty) {
          return FriendBalances(userId: userId, balances: net);
        }

        final groupIds =
            (memberships as List).map((m) => m['group_id'] as String).toList();

        // Fetch all expenses across these groups
        final expenses = await db
            .from('expenses')
            .select('id')
            .inFilter('group_id', groupIds);

        if ((expenses as List).isEmpty) {
          return FriendBalances(userId: userId, balances: net);
        }

        final expenseIds =
            (expenses as List).map((e) => e['id'] as String).toList();

        // Fetch splits and payments for these expenses
        final splits = await db
            .from('expense_splits')
            .select('expense_id,user_id,calculated_amount_owed')
            .inFilter('expense_id', expenseIds);

        final payments = await db
            .from('expense_payments')
            .select('expense_id,user_id,amount_paid')
            .inFilter('expense_id', expenseIds);

        // Build payments_by_expense index
        final paymentsByExpense = <String, List<Map<String, dynamic>>>{};
        for (final p in payments) {
          final expenseId = p['expense_id'] as String;
          paymentsByExpense.putIfAbsent(expenseId, () => []).add(p);
        }

        // Process splits with multi-payer allocation
        for (final s in splits) {
          final owerId = s['user_id'] as String;
          final owed = Decimal.parse(s['calculated_amount_owed'].toString());
          if (owed == Decimal.zero) continue;

          final expenseId = s['expense_id'] as String;
          final expensePayments = paymentsByExpense[expenseId] ?? [];
          final totalPaid = expensePayments.fold<Decimal>(
            Decimal.zero,
            (sum, p) => sum + Decimal.parse(p['amount_paid'].toString()),
          );

          if (totalPaid == Decimal.zero) continue;

          for (final p in expensePayments) {
            final payerId = p['user_id'] as String;
            if (payerId == owerId) continue;

            final payerAmount = Decimal.parse(p['amount_paid'].toString());
            final allocated = (owed * payerAmount) / totalPaid;
            final allocatedDecimal = Decimal.parse(allocated.toString());

            if (payerId == userId) {
              // Ower owes the caller
              net[owerId] = (net[owerId] ?? Decimal.zero) + allocatedDecimal;
            } else if (owerId == userId) {
              // Caller owes this payer
              net[payerId] = (net[payerId] ?? Decimal.zero) - allocatedDecimal;
            }
          }
        }

        // Apply settlements
        final settlements = await db
            .from('settlements')
            .select('debtor_id,creditor_id,amount')
            .inFilter('group_id', groupIds);

        for (final st in settlements) {
          final amount = Decimal.parse(st['amount'].toString());
          if (st['creditor_id'] == userId) {
            final other = st['debtor_id'] as String;
            net[other] = (net[other] ?? Decimal.zero) - amount;
          } else if (st['debtor_id'] == userId) {
            final other = st['creditor_id'] as String;
            net[other] = (net[other] ?? Decimal.zero) + amount;
          }
        }

        net.remove(userId);
        return FriendBalances(userId: userId, balances: net);
      },
    );
  }
}
