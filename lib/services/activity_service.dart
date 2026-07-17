import 'dart:isolate';

import 'package:decimal/decimal.dart';

import '../core/api_logger.dart';
import '../models/models.dart';
import 'supabase_service.dart';

/// Activity feed: expense/settlement creation and updates,
/// queried directly from Supabase instead of through backend API.
abstract final class ActivityService {
  /// Recent activity (expenses + settlements) across all groups for the user.
  /// Returns items in reverse-chronological order (newest first).
  static Future<List<ActivityItem>> getActivity(
    String userId, {
    int limit = 50,
  }) async {
    return ApiLogger.logSupabaseCall(
      operation: 'SELECT activity',
      table: 'expenses, settlements',
      call: () async {
        final db = SupabaseService.client;

        // Get all groups the user is a member of
        final memberships = await db
            .from('group_memberships')
            .select('group_id')
            .eq('user_id', userId);

        if ((memberships as List).isEmpty) {
          return [];
        }

        final groupIds =
            (memberships as List).map((m) => m['group_id'] as String).toList();

        // Fetch expenses and settlements in parallel
        final expensesFuture = db
            .from('expenses')
            .select(
              'id, description, group_id, groups(group_name, currency), created_at, total_amount, category',
            )
            .inFilter('group_id', groupIds)
            .order('created_at', ascending: false)
            .limit(limit);

        final settlementsFuture = db
            .from('settlements')
            .select(
              'id, amount, debtor_id, creditor_id, group_id, groups(group_name, currency), created_at',
            )
            .inFilter('group_id', groupIds)
            .order('created_at', ascending: false)
            .limit(limit);

        final expenses = await expensesFuture;
        final settlements = await settlementsFuture;

        if (expenses.length + settlements.length > 100) {
          return await Isolate.run(() {
            final items = <ActivityItem>[];
            for (final e in expenses) {
              final group = e['groups'] as Map<String, dynamic>?;
              items.add(
                ActivityItem(
                  type: 'expense',
                  id: e['id'] as String,
                  groupId: e['group_id'] as String,
                  groupName: (group?['group_name'] as String?) ?? 'Unknown Group',
                  currency: (group?['currency'] as String?) ?? 'PKR',
                  createdAt: DateTime.parse(e['created_at'] as String),
                  amount: Decimal.parse(e['total_amount'].toString()),
                  description: e['description'] as String?,
                  category: e['category'] as String?,
                ),
              );
            }
            for (final s in settlements) {
              final group = s['groups'] as Map<String, dynamic>?;
              items.add(
                ActivityItem(
                  type: 'settlement',
                  id: s['id'] as String,
                  groupId: s['group_id'] as String,
                  groupName: (group?['group_name'] as String?) ?? 'Unknown Group',
                  currency: (group?['currency'] as String?) ?? 'PKR',
                  createdAt: DateTime.parse(s['created_at'] as String),
                  amount: Decimal.parse(s['amount'].toString()),
                  debtorId: s['debtor_id'] as String?,
                  creditorId: s['creditor_id'] as String?,
                ),
              );
            }
            items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return items.take(limit).toList();
          });
        }

        // Convert to ActivityItems
        final items = <ActivityItem>[];

        // Add expenses
        for (final e in expenses) {
          final group = e['groups'] as Map<String, dynamic>?;
          items.add(
            ActivityItem(
              type: 'expense',
              id: e['id'] as String,
              groupId: e['group_id'] as String,
              groupName: (group?['group_name'] as String?) ?? 'Unknown Group',
              currency: (group?['currency'] as String?) ?? 'PKR',
              createdAt: DateTime.parse(e['created_at'] as String),
              amount: Decimal.parse(e['total_amount'].toString()),
              description: e['description'] as String?,
              category: e['category'] as String?,
            ),
          );
        }

        // Add settlements
        for (final s in settlements) {
          final group = s['groups'] as Map<String, dynamic>?;
          items.add(
            ActivityItem(
              type: 'settlement',
              id: s['id'] as String,
              groupId: s['group_id'] as String,
              groupName: (group?['group_name'] as String?) ?? 'Unknown Group',
              currency: (group?['currency'] as String?) ?? 'PKR',
              createdAt: DateTime.parse(s['created_at'] as String),
              amount: Decimal.parse(s['amount'].toString()),
              debtorId: s['debtor_id'] as String?,
              creditorId: s['creditor_id'] as String?,
            ),
          );
        }

        // Sort combined list by date (newest first)
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        // Return only the requested limit
        return items.take(limit).toList();
      },
    );
  }
}
