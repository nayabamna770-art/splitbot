import 'dart:isolate';

import 'package:decimal/decimal.dart';

import '../core/api_logger.dart';
import '../models/models.dart';
import 'supabase_service.dart';

/// Direct Supabase queries for expenses — no backend involved.
abstract final class ExpensesService {
  /// List all expenses in a group, ordered by most recent first.
  static Future<List<Expense>> listExpenses(String groupId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT expenses',
      table: 'expenses, expense_splits, expense_payments',
      call: () async {
        final db = SupabaseService.client;

        // Fetch all expenses for this group, ordered by created_at DESC
        final expensesData = await db
            .from('expenses')
            .select()
            .eq('group_id', groupId)
            .order('created_at', ascending: false);

        if ((expensesData as List).isEmpty) {
          return [];
        }

        final expenseIds =
            (expensesData as List).map((e) => e['id'] as String).toList();

        // Fetch splits and payments in parallel
        final splits = await db
            .from('expense_splits')
            .select()
            .inFilter('expense_id', expenseIds);

        final payments = await db
            .from('expense_payments')
            .select()
            .inFilter('expense_id', expenseIds);

        // Index splits and payments by expense_id
        final splitsByExpense = <String, List<Map<String, dynamic>>>{};
        for (final split in splits) {
          final expenseId = split['expense_id'] as String;
          splitsByExpense.putIfAbsent(expenseId, () => []).add(split);
        }

        final paymentsByExpense = <String, List<Map<String, dynamic>>>{};
        for (final payment in payments) {
          final expenseId = payment['expense_id'] as String;
          paymentsByExpense.putIfAbsent(expenseId, () => []).add(payment);
        }

        // Build Expense objects with their splits and payments
        final expensesList = expensesData as List;
        if (expensesList.length > 100) {
          return await Isolate.run(() {
            return [
              for (final expenseData in expensesList)
                Expense.fromJson({
                  ...expenseData,
                  'splits': splitsByExpense[expenseData['id']] ?? [],
                  'payments': paymentsByExpense[expenseData['id']] ?? [],
                })
            ];
          });
        }

        return [
          for (final expenseData in expensesList)
            Expense.fromJson({
              ...expenseData,
              'splits': splitsByExpense[expenseData['id']] ?? [],
              'payments': paymentsByExpense[expenseData['id']] ?? [],
            })
        ];
      },
    );
  }

  /// Get a single expense by ID with its splits and payments.
  static Future<Expense?> getExpense(String expenseId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT expense',
      table: 'expenses, expense_splits, expense_payments',
      call: () async {
        final db = SupabaseService.client;

        // Fetch the expense
        final expensesData =
            await db.from('expenses').select().eq('id', expenseId);

        if ((expensesData as List).isEmpty) {
          return null;
        }

        final expenseData = expensesData.first;

        // Fetch splits and payments for this expense
        final splits = await db
            .from('expense_splits')
            .select()
            .eq('expense_id', expenseId);

        final payments = await db
            .from('expense_payments')
            .select()
            .eq('expense_id', expenseId);

        return Expense.fromJson({
          ...expenseData,
          'splits': splits,
          'payments': payments,
        });
      },
    );
  }

  /// Create a new expense via Edge Function.
  static Future<Expense> createExpense({
    required String groupId,
    required Map<String, Decimal> payments,
    required String description,
    required Decimal totalAmount,
    required SplitStrategy strategy,
    List<String>? participantIds,
    Map<String, Decimal>? amounts,
    Map<String, Decimal>? percentages,
    Map<String, Decimal>? shares,
    Map<String, Decimal>? adjustments,
    String category = 'general',
    String? receiptUrl,
  }) async {
    final body = {
      'group_id': groupId,
      'payments': payments.map((k, v) => MapEntry(k, v.toDouble())),
      'description': description,
      'total_amount': totalAmount.toDouble(),
      'split_strategy': strategy.wireValue,
      'category': category,
      'receipt_url': receiptUrl,
      'participant_ids': participantIds,
      'amounts': amounts?.map((k, v) => MapEntry(k, v.toDouble())),
      'percentages': percentages?.map((k, v) => MapEntry(k, v.toDouble())),
      'shares': shares?.map((k, v) => MapEntry(k, v.toDouble())),
      'adjustments': adjustments?.map((k, v) => MapEntry(k, v.toDouble())),
    };

    final response = await SupabaseService.client.functions.invoke(
      'create-expense',
      body: body,
    );
    // Handle both direct Map response and wrapped responses
    final data = response is Map ? response : (response as dynamic)?.data ?? response;
    return Expense.fromJson(data as Map<String, dynamic>);
  }

  /// Update an existing expense via Edge Function.
  static Future<Expense> updateExpense({
    required String expenseId,
    required String groupId,
    required Map<String, Decimal> payments,
    required String description,
    required Decimal totalAmount,
    required SplitStrategy strategy,
    List<String>? participantIds,
    Map<String, Decimal>? amounts,
    Map<String, Decimal>? percentages,
    Map<String, Decimal>? shares,
    Map<String, Decimal>? adjustments,
    String category = 'general',
    String? receiptUrl,
  }) async {
    final body = {
      'expense_id': expenseId,
      'group_id': groupId,
      'payments': payments.map((k, v) => MapEntry(k, v.toDouble())),
      'description': description,
      'total_amount': totalAmount.toDouble(),
      'split_strategy': strategy.wireValue,
      'category': category,
      'receipt_url': receiptUrl,
      'participant_ids': participantIds,
      'amounts': amounts?.map((k, v) => MapEntry(k, v.toDouble())),
      'percentages': percentages?.map((k, v) => MapEntry(k, v.toDouble())),
      'shares': shares?.map((k, v) => MapEntry(k, v.toDouble())),
      'adjustments': adjustments?.map((k, v) => MapEntry(k, v.toDouble())),
    };

    final response = await SupabaseService.client.functions.invoke(
      'update-expense',
      body: body,
    );
    // Handle both direct Map response and wrapped responses
    final data = response is Map ? response : (response as dynamic)?.data ?? response;
    return Expense.fromJson(data as Map<String, dynamic>);
  }

  /// Delete an expense by ID.
  static Future<void> deleteExpense(String expenseId) async {
    return ApiLogger.logSupabaseCall(
      operation: 'DELETE expense',
      table: 'expenses',
      call: () async {
        final db = SupabaseService.client;
        await db.from('expenses').delete().eq('id', expenseId);
      },
    );
  }
}
