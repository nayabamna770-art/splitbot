import 'package:decimal/decimal.dart';

/// Formats a money amount with its currency code, e.g. "PKR 1,250.00".
/// Splitwise-parity display — the group's `currency` column (root
/// ARCHITECTURE.md §5) drives this; there's no exchange-rate conversion,
/// each group just has one currency for all its expenses (PRD non-goal:
/// multi-currency).
String formatMoney(Decimal amount, String currencyCode) =>
    '$currencyCode ${amount.toStringAsFixed(2)}';
