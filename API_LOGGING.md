# API Call Logging & Performance Monitoring

## Overview

The app now logs all Supabase and backend API calls with millisecond timing, making it easy to identify performance bottlenecks and measure optimization impact.

## Viewing Logs

### Option 1: Flutter DevTools (Recommended)
```bash
flutter run  # or attach to a running app
# In the console, logs appear in real-time with colors
```

### Option 2: Logcat (Android)
```bash
adb logcat | grep -E "(Backend|Supabase|API)"
```

### Option 3: Xcode Console (iOS)
Run on device, open Xcode Organizer, view device logs

## Log Format

### Backend API Calls
```
⚙️ Backend ▶ GET /balances/group-123
⚙️ Backend ✓ GET /balances/group-123 completed in 245ms

⚙️ Backend ▶ GET /expenses?group_id=abc
⚙️ Backend ✓ GET /expenses?group_id=abc completed in 156ms

⚙️ Backend ✗ GET /activity?user_id=xyz&limit=50 failed after 3450ms: SocketException
```

### Supabase Calls
```
📘 Supabase ▶ SELECT groups on group_memberships
📘 Supabase ✓ SELECT groups on group_memberships completed in 120ms

📘 Supabase ▶ SELECT members on group_memberships
📘 Supabase ✓ SELECT members on group_memberships completed in 95ms

📘 Supabase ✗ SELECT groups on group_memberships failed after 5000ms: Error
```

### Parallel API Calls
```
🌐 API ▶ Load group dashboard (parallel: getBalances, members)
🌐 API ✓ Load group dashboard completed in 350ms

🌐 API ▶ Load activity feed (parallel: getActivity, getActivity)
🌐 API ✓ Load activity feed completed in 420ms
```

## Understanding the Timings

- **Timing includes network + parsing** — the total time from when the request starts to when data is ready for the UI
- **Parallel calls show combined timing** — e.g., if 2 calls take 200ms each in parallel, the total is ~200ms, not 400ms
- **Failed calls show the duration before failure** — useful for identifying timeout issues

## Example Performance Profile

When loading the Group Dashboard, you might see:

```
🌐 API ▶ Load group dashboard (parallel: getBalances, members)
⚙️ Backend ▶ GET /balances/group-123
📘 Supabase ▶ SELECT members on group_memberships
⚙️ Backend ✓ GET /balances/group-123 completed in 245ms
📘 Supabase ✓ SELECT members on group_memberships completed in 120ms
🌐 API ✓ Load group dashboard completed in 350ms
```

This tells you:
- Backend balances took 245ms
- Supabase members took 120ms
- They ran in parallel, so total was 245ms (the slower one)
- Data processing/rendering happened in the remaining 105ms

## Endpoints Being Logged

### Backend Endpoints
- `GET /balances/{group_id}` — group balances & settlements
- `GET /balances/friends/{user_id}` — friend-to-friend balances
- `GET /activity?user_id={id}&limit={limit}` — activity feed
- `GET /expenses?group_id={id}` — group expense list

### Supabase Queries
- `SELECT groups` from `group_memberships` — list user's groups
- `SELECT members` from `group_memberships` — list group members

## Adding Logging to New Calls

### Backend Call
```dart
static Future<MyData> myEndpoint() async {
  return ApiLogger.logBackendCall(
    method: 'GET',
    endpoint: '/my-endpoint',
    call: () => _yourApiCall(),
  );
}
```

### Supabase Call
```dart
static Future<List<T>> myQuery() async {
  return ApiLogger.logSupabaseCall(
    operation: 'SELECT items',
    table: 'my_table',
    call: () => SupabaseService.client.from('my_table').select('*'),
  );
}
```

### Parallel Calls
```dart
final data = await ApiLogger.logParallelCalls(
  operation: 'Load dashboard',
  calls: ['call1', 'call2'],
  call: () => (call1(), call2()).wait,
);
```

## Performance Targets

- Supabase queries: **< 200ms** (typical: 50-150ms)
- Backend API calls: **< 500ms** (varies with network)
- Screen load (parallel): **< 1000ms** (typical: 300-600ms)
- Timeout threshold: **15s** (configurable in api_service.dart)

## Troubleshooting Slow Calls

1. **Check the breakdown** — which call is slow? Backend or DB?
2. **Network vs processing** — is the latency network-based or server-based?
3. **Cold start** — first Vercel call may take 2-3s; subsequent calls are faster
4. **Parallel efficiency** — if you see sequential timing for parallel calls, there's a race condition

## Disabling Logs

To disable logs in release builds, modify `api_logger.dart`:

```dart
if (kDebugMode) {
  debugPrint('...');
}
```

(Logs are only printed in debug/profile mode anyway due to how `debugPrint` works.)
