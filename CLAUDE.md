# CLAUDE.md — SplitBot Frontend (Flutter)

Instructions for any AI agent (or human) working inside `frontend/`. This file governs the Flutter app only; the backend and project-wide docs live at the repo root.

## Read order (before writing any code)

1. `frontend/MEMORY.md` — current frontend state, decisions, gotchas. **Newest truth.**
2. `frontend/DESIGN.md` — UI/UX direction (Cupertino-first). All UI work must conform to it.
3. Root `ARCHITECTURE.md` — stack, data flow, DB schema, realtime design.
4. Root `PRD.md` — requirements (esp. FR-16/FR-17/FR-18 for the app).
5. Root `MEMORY.md` — project-wide state. Root `CONCEPT.MD` is historical only — its Flutter realtime snippet uses an outdated API; never copy from it.

## Project layout

```
frontend/
├── CLAUDE.md            # this file
├── DESIGN.md            # UI/UX direction — Cupertino-first
├── MEMORY.md            # living frontend state — UPDATE AFTER EVERY SESSION
├── pubspec.yaml         # project: splitbot; supabase_flutter ^2.x
├── android/ ios/        # only targets (created with --platforms=android,ios)
├── lib/
│   ├── main.dart        # Supabase bootstrap + CupertinoTabScaffold shell
│   │                    #   (tabs: Groups | Activity | Account)
│   ├── core/
│   │   ├── env.dart     # SUPABASE_URL / anon key placeholders (--dart-define)
│   │   └── theme.dart   # CupertinoThemeData (light/dark)
│   ├── models/          # models.dart barrel — schema mapping documented, stubs
│   ├── services/
│   │   ├── supabase_service.dart  # Supabase.initialize wrapper + client accessor
│   │   └── realtime_service.dart  # realtime subscription stub (v2 API notes)
│   ├── screens/         # groups, group_dashboard, expenses, add_expense,
│   │                    #   settle_up — Cupertino stub widgets
│   └── widgets/         # widgets.dart barrel — shared widgets go here
└── test/                # widget_test.dart smoke test (tab shell)
```

## Hard rules

- **Anon/publishable key only.** The Supabase **service-role key must NEVER appear anywhere in this app** — not in code, not in `--dart-define`, not in comments-as-examples. The client relies on RLS; privileged logic belongs to the backend.
- **Realtime uses the supabase_flutter v2 API**: `channel.onPostgresChanges(event:, schema:, table:, filter:, callback:)` then `.subscribe()`. The old `channel().on(RealtimeListenTypes...)` pattern from CONCEPT.MD is dead — do not use it. Remove channels on dispose.
- **Cupertino-first UI.** New screens use Cupertino widgets (or `.adaptive` constructors) per `DESIGN.md`. Don't introduce Material-styled screens.
- **True modals need `Navigator.of(context, rootNavigator: true).push(...)`.** `CupertinoPageRoute(fullscreenDialog: true)` alone does NOT hide the tab bar when pushed through a tab's own nested Navigator (the default inside `CupertinoTabView`) — it just becomes another push in that tab's stack, tab bar still visible underneath. Confirmed visually on-device: looked like a bug (a "modal" with the tab bar still showing) until switched to `rootNavigator: true`. Every compose/create screen (Add Expense, New Group, Settle Up, Add Friend) uses this pattern — follow it for any new modal-style screen, and give it an explicit `leading` "Cancel" button (automatic back-chevron leading reads wrong on a modal, per iOS HIG).
- **Haptics, empty states:** use `lib/core/haptics.dart` (`AppHaptics.light/medium/selection`, or the `haptic()`/`hapticStrong()` callback wrappers) on every button, row tap, and selection control — light for routine actions, selection for pickers/segmented-controls/checkboxes, medium for destructive confirmations and pull-to-refresh. Use the shared `EmptyState` widget (icon + message + optional action) for empty lists instead of bare `Text` — keep it out of `CupertinoListSection` so the icon/message aren't cramped inside a grouped-list row.
- **Never `setState(() => field = someFuture)`.** An arrow-body closure returns its expression; if that expression is a `Future` (assigning the result of an async call, e.g. `_data = ApiService.foo()`), `setState` throws "callback argument returned a Future" at runtime — `flutter analyze` does NOT catch this, since `setState` accepts any `void Function()` and Dart allows a non-void arrow body to satisfy that type. Hit twice already (groups_screen.dart, friends_screen.dart) before being caught by live device testing / a widget test. Always use a block body — `setState(() { field = future; });` — when the assigned value is a Future.
- **Money is not a double.** NUMERIC values from PostgREST must be handled without binary-float arithmetic errors (root PRD NFR-2). Display formatting is fine; never compute splits with `double` accumulation.
- **Update `frontend/MEMORY.md` after each session**: what changed, decisions made, gotchas found. Do not edit the root `MEMORY.md`/`ROADMAP.md` from frontend work — the orchestrator owns those.
- No real credentials in the repo. `lib/core/env.dart` keeps empty placeholders; real values via `--dart-define`.
- Platforms are android + ios only. Don't add web/desktop targets without an explicit decision.

## Conventions

- Dart/Flutter defaults: `flutter_lints` (see `analysis_options.yaml`), `dart format` formatting.
- File names `snake_case.dart`; screens end in `_screen.dart`; services in `_service.dart`.
- Barrels: `models/models.dart`, `widgets/widgets.dart` — export new files there.
- State management is **not chosen yet** (open decision in `MEMORY.md`). Until decided, keep stubs `StatelessWidget`/`StatefulWidget` — do not unilaterally add Riverpod/Bloc/Provider.
- Verify with `flutter analyze` and `flutter test` before finishing any task.
