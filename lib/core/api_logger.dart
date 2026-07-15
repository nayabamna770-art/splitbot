import 'package:flutter/foundation.dart';

/// API call timing and performance logger.
/// Logs all Supabase and backend API calls with detailed timing breakdowns.
class ApiLogger {
  static const String _tag = '🌐 API';
  static const String _supabaseTag = '📘 Supabase';
  static const String _backendTag = '⚙️ Backend';

  /// Log a Supabase call with timing.
  static Future<T> logSupabaseCall<T>({
    required String operation,
    required String table,
    required Future<T> Function() call,
  }) async {
    final startTime = DateTime.now();
    try {
      debugPrint(
        '[$_supabaseTag] ▶ $operation on "$table"',
      );
      final result = await call();
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_supabaseTag] ✓ $operation on "$table" completed in ${duration.inMilliseconds}ms',
      );
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_supabaseTag] ✗ $operation on "$table" failed after ${duration.inMilliseconds}ms: $e',
      );
      rethrow;
    }
  }

  /// Log a backend API call with timing.
  static Future<T> logBackendCall<T>({
    required String method,
    required String endpoint,
    required Future<T> Function() call,
  }) async {
    final startTime = DateTime.now();
    try {
      debugPrint(
        '[$_backendTag] ▶ $method $endpoint',
      );
      final result = await call();
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_backendTag] ✓ $method $endpoint completed in ${duration.inMilliseconds}ms',
      );
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_backendTag] ✗ $method $endpoint failed after ${duration.inMilliseconds}ms: $e',
      );
      rethrow;
    }
  }

  /// Log a batch of parallel calls and their combined timing.
  static Future<T> logParallelCalls<T>({
    required String operation,
    required List<String> calls,
    required Future<T> Function() call,
  }) async {
    final startTime = DateTime.now();
    try {
      debugPrint(
        '[$_tag] ▶ $operation (parallel: ${calls.join(', ')})',
      );
      final result = await call();
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_tag] ✓ $operation completed in ${duration.inMilliseconds}ms',
      );
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      debugPrint(
        '[$_tag] ✗ $operation failed after ${duration.inMilliseconds}ms: $e',
      );
      rethrow;
    }
  }

  /// Log screen load timing.
  static void logScreenLoad(String screenName, Duration duration) {
    debugPrint(
      '📱 Screen: $screenName loaded in ${duration.inMilliseconds}ms',
    );
  }

  /// Log data processing timing.
  static void logDataProcessing(String operation, Duration duration) {
    debugPrint(
      '⚙️ Processing: $operation took ${duration.inMilliseconds}ms',
    );
  }
}
