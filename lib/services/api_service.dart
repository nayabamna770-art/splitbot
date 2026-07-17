import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/api_logger.dart';
import '../core/env.dart';
import '../models/models.dart';
import 'supabase_service.dart';

const _timeout = Duration(seconds: 15);

/// Raised when the backend rejects a request (validation error, not found,
/// or the API isn't configured at all — see [Env.apiBaseUrl]).
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Thin client for the FastAPI backend — expenses/settlements/balances.
///
/// This is the ONLY place that creates/edits expenses or reads balances:
/// split computation and debt simplification live in the backend
/// (backend/app/services/split_engine.py, debt_simplifier.py) and must not
/// be reimplemented in Dart (root ARCHITECTURE.md §4). Reads that don't
/// need computation (groups, members) go straight to Supabase instead —
/// see lib/services/groups_service.dart.
abstract final class ApiService {
  static Uri _uri(String path, [Map<String, String>? query]) {
    if (!Env.isApiConfigured) {
      throw ApiException(
        'Backend API isn\'t configured — see lib/core/env.dart '
        '(API_BASE_URL).',
      );
    }
    return Uri.parse('${Env.apiBaseUrl}$path').replace(queryParameters: query);
  }

  static Never _throwFor(http.Response res) {
    String detail;
    try {
      final body = jsonDecode(res.body);
      detail = body is Map
          ? (body['detail']?.toString() ?? res.body)
          : res.body;
    } catch (_) {
      detail = res.body;
    }
    throw ApiException(detail, statusCode: res.statusCode);
  }

  static const _headers = {'Content-Type': 'application/json'};

  /// Runs an HTTP call with a fixed timeout, translating timeouts/dropped
  /// connections into a friendly [ApiException] instead of letting the UI
  /// spin forever or crash on an unhandled SocketException/TimeoutException
  /// (both real risks against a free-tier Vercel deployment's cold starts).
  static Future<http.Response> _send(
    Future<http.Response> Function() call,
  ) async {
    try {
      return await call().timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Try again.');
    } on SocketException {
      throw ApiException(
        'No connection to the server. Check your network and try again.',
      );
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    }
  }

  static Future<http.Response> _get(Uri uri) => _send(() => http.get(uri));
  static Future<http.Response> _post(Uri uri, {String? body}) =>
      _send(() => http.post(uri, headers: _headers, body: body));
  static Future<http.Response> _put(Uri uri, {String? body}) =>
      _send(() => http.put(uri, headers: _headers, body: body));
  static Future<http.Response> _delete(Uri uri) =>
      _send(() => http.delete(uri));

  // ---------- expenses -----------------------------------------------------

  static Map<String, dynamic> _expenseBody({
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
  }) => {
    'group_id': groupId,
    'payments': payments.map((k, v) => MapEntry(k, v.toString())),
    'description': description,
    'total_amount': totalAmount.toString(),
    'split_strategy': strategy.wireValue,
    'category': category,
    'receipt_url': ?receiptUrl,
    'participant_ids': ?participantIds,
    'amounts': ?amounts?.map((k, v) => MapEntry(k, v.toString())),
    'percentages': ?percentages?.map((k, v) => MapEntry(k, v.toString())),
    'shares': ?shares?.map((k, v) => MapEntry(k, v.toString())),
    'adjustments': ?adjustments?.map((k, v) => MapEntry(k, v.toString())),
  };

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
    final res = await _post(
      _uri('/expenses'),
      body: jsonEncode(
        _expenseBody(
          groupId: groupId,
          payments: payments,
          description: description,
          totalAmount: totalAmount,
          strategy: strategy,
          participantIds: participantIds,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: category,
          receiptUrl: receiptUrl,
        ),
      ),
    );
    if (res.statusCode != 201) _throwFor(res);
    return Expense.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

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
    final res = await _put(
      _uri('/expenses/$expenseId'),
      body: jsonEncode(
        _expenseBody(
          groupId: groupId,
          payments: payments,
          description: description,
          totalAmount: totalAmount,
          strategy: strategy,
          participantIds: participantIds,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: category,
          receiptUrl: receiptUrl,
        ),
      ),
    );
    if (res.statusCode != 200) _throwFor(res);
    return Expense.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  static Future<List<Expense>> listExpenses(String groupId) async {
    return ApiLogger.logBackendCall(
      method: 'GET',
      endpoint: '/expenses?group_id=$groupId',
      call: () async {
        final res = await _get(_uri('/expenses', {'group_id': groupId}));
        if (res.statusCode != 200) _throwFor(res);
        return (jsonDecode(res.body) as List)
            .map((e) => Expense.fromJson(e as Map<String, dynamic>))
            .toList();
      },
    );
  }

  static Future<Expense> getExpense(String expenseId) async {
    final res = await _get(_uri('/expenses/$expenseId'));
    if (res.statusCode != 200) _throwFor(res);
    return Expense.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  static Future<void> deleteExpense(String expenseId) async {
    final res = await _delete(_uri('/expenses/$expenseId'));
    if (res.statusCode != 204) _throwFor(res);
  }

  // ---------- settlements ---------------------------------------------------

  static Future<Settlement> createSettlement({
    required String groupId,
    required String debtorId,
    required String creditorId,
    required Decimal amount,
  }) async {
    final res = await _post(
      _uri('/settlements'),
      body: jsonEncode({
        'group_id': groupId,
        'debtor_id': debtorId,
        'creditor_id': creditorId,
        'amount': amount.toString(),
      }),
    );
    if (res.statusCode != 201) _throwFor(res);
    return Settlement.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  static Future<List<Settlement>> listSettlements(String groupId) async {
    final res = await _get(_uri('/settlements', {'group_id': groupId}));
    if (res.statusCode != 200) _throwFor(res);
    return (jsonDecode(res.body) as List)
        .map((e) => Settlement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ---------- balances --------------------------------------------------------

  static Future<GroupBalances> getBalances(String groupId) async {
    return ApiLogger.logBackendCall(
      method: 'GET',
      endpoint: '/balances/$groupId',
      call: () async {
        final res = await _get(_uri('/balances/$groupId'));
        if (res.statusCode != 200) _throwFor(res);
        return GroupBalances.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
      },
    );
  }

  static Future<FriendBalances> getFriendBalances(String userId) async {
    return ApiLogger.logBackendCall(
      method: 'GET',
      endpoint: '/balances/friends/$userId',
      call: () async {
        final res = await _get(_uri('/balances/friends/$userId'));
        if (res.statusCode != 200) _throwFor(res);
        return FriendBalances.fromJson(
          jsonDecode(res.body) as Map<String, dynamic>,
        );
      },
    );
  }

  // ---------- activity ---------------------------------------------------

  static Future<List<ActivityItem>> getActivity(
    String userId, {
    int limit = 50,
  }) async {
    return ApiLogger.logBackendCall(
      method: 'GET',
      endpoint: '/activity?user_id=$userId&limit=$limit',
      call: () async {
        final res = await _get(
          _uri('/activity', {'user_id': userId, 'limit': '$limit'}),
        );
        if (res.statusCode != 200) _throwFor(res);
        return (jsonDecode(res.body) as List)
            .map((e) => ActivityItem.fromJson(e as Map<String, dynamic>))
            .toList();
      },
    );
  }

  // ---------- notifications ------------------------------------------------

  /// Fire-and-forget: only the backend holds the Firebase service-account
  /// key, so this is how the client (which writes friend_requests directly
  /// to Supabase — see FriendsService) triggers the actual push. Callers
  /// should swallow errors; a failed notification must never block the
  /// underlying friend-request action.
  static Future<void> notifyFriendRequest({
    required String requesterId,
    required String addresseeId,
    required String event,
    String? requestId,
  }) async {
    try {
      final db = SupabaseService.client;
      
      if (event == 'sent') {
        final requesterRes = await db
            .from('users')
            .select('display_name')
            .eq('id', requesterId)
            .maybeSingle();
        final requesterName = requesterRes?['display_name'] ?? 'Someone';

        await db.functions.invoke('send-notification', body: {
          'userId': addresseeId,
          'title': 'New friend request',
          'body': '$requesterName wants to be your friend on SplitBot',
          'data': {
            'type': 'friend_request',
            'event': 'sent',
            'request_id': ?requestId,
          },
        });
      } else if (event == 'accepted') {
        final addresseeRes = await db
            .from('users')
            .select('display_name')
            .eq('id', addresseeId)
            .maybeSingle();
        final addresseeName = addresseeRes?['display_name'] ?? 'Someone';

        await db.functions.invoke('send-notification', body: {
          'userId': requesterId,
          'title': 'Friend request accepted',
          'body': '$addresseeName accepted your friend request',
          'data': {
            'type': 'friend_request',
            'event': 'accepted',
            'request_id': ?requestId,
          },
        });
      }
    } catch (e) {
      debugPrint('Failed to send friend-request push notification: $e');
    }
  }
}
