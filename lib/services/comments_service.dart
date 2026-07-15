import '../models/models.dart';
import 'supabase_service.dart';
import 'user_service.dart';

/// Expense comments — direct Supabase access (RLS via
/// private.is_expense_group_member(), migration 006). No backend
/// computation involved, same rationale as GroupsService/FriendsService.
abstract final class CommentsService {
  static Future<List<ExpenseComment>> forExpense(String expenseId) async {
    final rows = await SupabaseService.client
        .from('expense_comments')
        .select('*, users(*)')
        .eq('expense_id', expenseId)
        .order('created_at');
    return (rows as List)
        .map((r) => ExpenseComment.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  static Future<void> add(String expenseId, String body) async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) throw StateError('Not signed in.');
    await SupabaseService.client.from('expense_comments').insert({
      'expense_id': expenseId,
      'user_id': userId,
      'body': body,
    });
  }

  static Future<void> delete(String commentId) => SupabaseService.client
      .from('expense_comments')
      .delete()
      .eq('id', commentId);
}
