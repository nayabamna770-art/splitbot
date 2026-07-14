/// SplitBot data models, mirroring the Supabase schema (root ARCHITECTURE.md
/// §5) and the backend's response shapes (backend/app/schemas/*.py).
///
/// Money fields use package:decimal, never double (root PRD.md NFR-2) —
/// PostgREST/the backend both serialize NUMERIC as JSON strings.
library;

import 'package:decimal/decimal.dart';

Decimal _decimal(Object? value) => Decimal.parse(value.toString());

/// `public.users` row.
class AppUser {
  const AppUser({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    this.whatsappPhone,
    this.email,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    displayName: json['display_name'] as String,
    avatarUrl: json['avatar_url'] as String?,
    whatsappPhone: json['whatsapp_phone'] as String?,
    email: json['email'] as String?,
  );

  final String id;
  final String displayName;
  final String? avatarUrl;
  final String? whatsappPhone;
  final String? email;
}

/// `public.groups` row.
class Group {
  const Group({
    required this.id,
    required this.groupName,
    required this.currency,
    this.whatsappGroupId,
    this.createdBy,
  });

  factory Group.fromJson(Map<String, dynamic> json) => Group(
    id: json['id'] as String,
    groupName: json['group_name'] as String,
    currency: json['currency'] as String? ?? 'PKR',
    whatsappGroupId: json['whatsapp_group_id'] as String?,
    createdBy: json['created_by'] as String?,
  );

  final String id;
  final String groupName;
  final String currency;
  final String? whatsappGroupId;
  final String? createdBy;
}

/// A friendship's status from `public.friend_requests`.
enum FriendRequestStatus { pending, accepted, declined }

extension FriendRequestStatusJson on FriendRequestStatus {
  String get wireValue => switch (this) {
    FriendRequestStatus.pending => 'pending',
    FriendRequestStatus.accepted => 'accepted',
    FriendRequestStatus.declined => 'declined',
  };

  static FriendRequestStatus fromWire(String value) => switch (value) {
    'pending' => FriendRequestStatus.pending,
    'accepted' => FriendRequestStatus.accepted,
    'declined' => FriendRequestStatus.declined,
    _ => throw ArgumentError('Unknown friend request status: $value'),
  };
}

/// `public.friend_requests` row, with the other party's profile embedded
/// (queried via a PostgREST resource-embedding join — see FriendsService).
class FriendRequest {
  const FriendRequest({
    required this.id,
    required this.requesterId,
    required this.addresseeId,
    required this.status,
    required this.createdAt,
    required this.otherUser,
  });

  factory FriendRequest.fromJson(
    Map<String, dynamic> json, {
    required String otherUserKey,
  }) => FriendRequest(
    id: json['id'] as String,
    requesterId: json['requester_id'] as String,
    addresseeId: json['addressee_id'] as String,
    status: FriendRequestStatusJson.fromWire(json['status'] as String),
    createdAt: DateTime.parse(json['created_at'] as String),
    otherUser: AppUser.fromJson(json[otherUserKey] as Map<String, dynamic>),
  );

  final String id;
  final String requesterId;
  final String addresseeId;
  final FriendRequestStatus status;
  final DateTime createdAt;
  final AppUser otherUser;
}

/// The five Splitwise split strategies (ARCHITECTURE.md §4).
enum SplitStrategy { equal, exact, percent, shares, adjustment }

extension SplitStrategyJson on SplitStrategy {
  String get wireValue => switch (this) {
    SplitStrategy.equal => 'EQUAL',
    SplitStrategy.exact => 'EXACT',
    SplitStrategy.percent => 'PERCENT',
    SplitStrategy.shares => 'SHARES',
    SplitStrategy.adjustment => 'ADJUSTMENT',
  };

  String get label => switch (this) {
    SplitStrategy.equal => 'Equal',
    SplitStrategy.exact => 'Exact',
    SplitStrategy.percent => 'Percent',
    SplitStrategy.shares => 'Shares',
    SplitStrategy.adjustment => 'Adjustment',
  };

  static SplitStrategy fromWire(String value) => switch (value) {
    'EQUAL' => SplitStrategy.equal,
    'EXACT' => SplitStrategy.exact,
    'PERCENT' => SplitStrategy.percent,
    'SHARES' => SplitStrategy.shares,
    'ADJUSTMENT' => SplitStrategy.adjustment,
    _ => throw ArgumentError('Unknown split strategy: $value'),
  };
}

enum TransactionOrigin { whatsapp, mobileApp }

extension TransactionOriginJson on TransactionOrigin {
  String get wireValue =>
      this == TransactionOrigin.whatsapp ? 'WHATSAPP' : 'MOBILE_APP';

  static TransactionOrigin fromWire(String value) =>
      value == 'WHATSAPP' ? TransactionOrigin.whatsapp : TransactionOrigin.mobileApp;
}

/// `public.expense_splits` row (or the backend's ExpenseSplitOut shape).
class ExpenseSplit {
  const ExpenseSplit({
    required this.userId,
    required this.calculatedAmountOwed,
    this.shareCoefficient,
  });

  factory ExpenseSplit.fromJson(Map<String, dynamic> json) => ExpenseSplit(
    userId: json['user_id'] as String,
    calculatedAmountOwed: _decimal(json['calculated_amount_owed']),
    shareCoefficient: json['share_coefficient'] == null
        ? null
        : _decimal(json['share_coefficient']),
  );

  final String userId;
  final Decimal calculatedAmountOwed;
  final Decimal? shareCoefficient;
}

/// `public.expenses` row, with its splits (backend's ExpenseOut shape).
class Expense {
  const Expense({
    required this.id,
    required this.groupId,
    required this.payerId,
    required this.description,
    required this.totalAmount,
    required this.splitStrategy,
    required this.loggedVia,
    required this.createdAt,
    this.splits = const [],
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    groupId: json['group_id'] as String,
    payerId: json['payer_id'] as String,
    description: json['description'] as String,
    totalAmount: _decimal(json['total_amount']),
    splitStrategy: SplitStrategyJson.fromWire(json['split_strategy'] as String),
    loggedVia: TransactionOriginJson.fromWire(json['logged_via'] as String),
    createdAt: DateTime.parse(json['created_at'] as String),
    splits: ((json['splits'] as List?) ?? const [])
        .map((e) => ExpenseSplit.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  final String groupId;
  final String payerId;
  final String description;
  final Decimal totalAmount;
  final SplitStrategy splitStrategy;
  final TransactionOrigin loggedVia;
  final DateTime createdAt;
  final List<ExpenseSplit> splits;
}

/// `public.settlements` row.
class Settlement {
  const Settlement({
    required this.id,
    required this.groupId,
    required this.debtorId,
    required this.creditorId,
    required this.amount,
    required this.loggedVia,
    required this.createdAt,
  });

  factory Settlement.fromJson(Map<String, dynamic> json) => Settlement(
    id: json['id'] as String,
    groupId: json['group_id'] as String,
    debtorId: json['debtor_id'] as String,
    creditorId: json['creditor_id'] as String,
    amount: _decimal(json['amount']),
    loggedVia: TransactionOriginJson.fromWire(json['logged_via'] as String),
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  final String id;
  final String groupId;
  final String debtorId;
  final String creditorId;
  final Decimal amount;
  final TransactionOrigin loggedVia;
  final DateTime createdAt;
}

/// A suggested transfer from the debt simplifier (backend's response shape).
class SuggestedSettlement {
  const SuggestedSettlement({
    required this.debtorId,
    required this.creditorId,
    required this.amount,
  });

  factory SuggestedSettlement.fromJson(Map<String, dynamic> json) =>
      SuggestedSettlement(
        debtorId: json['debtor_id'] as String,
        creditorId: json['creditor_id'] as String,
        amount: _decimal(json['amount']),
      );

  final String debtorId;
  final String creditorId;
  final Decimal amount;
}

/// GET /balances/{group_id} response.
class GroupBalances {
  const GroupBalances({
    required this.groupId,
    required this.balances,
    required this.suggestedSettlements,
  });

  factory GroupBalances.fromJson(Map<String, dynamic> json) => GroupBalances(
    groupId: json['group_id'] as String,
    balances: (json['balances'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, _decimal(v)),
    ),
    suggestedSettlements: (json['suggested_settlements'] as List)
        .map((e) => SuggestedSettlement.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final String groupId;
  final Map<String, Decimal> balances;
  final List<SuggestedSettlement> suggestedSettlements;
}
