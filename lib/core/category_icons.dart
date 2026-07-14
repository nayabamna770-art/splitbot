import 'package:flutter/cupertino.dart';

import '../models/models.dart';

/// Cupertino glyph for an expense category (wire string, e.g. "food").
/// Falls back to a generic receipt icon for unknown/general categories.
IconData iconForCategory(String? category) {
  final c = ExpenseCategoryJson.fromWire(category ?? 'general');
  return switch (c) {
    ExpenseCategory.food => CupertinoIcons.flame_fill,
    ExpenseCategory.groceries => CupertinoIcons.bag_fill,
    ExpenseCategory.transport => CupertinoIcons.car_fill,
    ExpenseCategory.entertainment => CupertinoIcons.film_fill,
    ExpenseCategory.utilities => CupertinoIcons.bolt_fill,
    ExpenseCategory.rent => CupertinoIcons.house_alt_fill,
    ExpenseCategory.travel => CupertinoIcons.airplane,
    ExpenseCategory.shopping => CupertinoIcons.cart_fill,
    ExpenseCategory.health => CupertinoIcons.heart_fill,
    ExpenseCategory.other => CupertinoIcons.ellipsis_circle_fill,
    ExpenseCategory.general => CupertinoIcons.doc_text_fill,
  };
}
