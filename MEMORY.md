# MEMORY — SplitBot Frontend (living state)

> **Purpose:** persistent context for any agent or human working on the Flutter app. Read this first, then `DESIGN.md`, then root `ARCHITECTURE.md`/`PRD.md`. **Update this file whenever a frontend decision is made, work completes, or a gotcha is discovered.** Newest entries first within each section. Do not edit root `MEMORY.md`/`ROADMAP.md` from frontend sessions — the orchestrator owns those.

---

## Current State (updated 2026-07-13, auth + push session)

- **Phase:** scaffold + **auth flow & FCM scaffolding complete**, all against placeholders (nothing provisioned yet — no Supabase/Google/Firebase cloud resources exist).
- **Auth gate** (`lib/main.dart`): env unconfigured → `NotConfiguredScreen` (friendly, no crash, never touches `Supabase.instance`); configured + signed out → auth flow (`WelcomeScreen` → sign-up / log-in / Google); signed in → the `CupertinoTabScaffold` shell. `AuthGate` listens to `onAuthStateChange`, and presents `NewPasswordScreen` (full-screen sheet) on `passwordRecovery` deep-link events.
- **Auth screens** in `lib/screens/auth/`: welcome, sign_up (display name/email/password+confirm, inline validation, "check your email" state), log_in, forgot_password, new_password. Account tab is now real: `lib/screens/account_screen.dart` (profile list + action-sheet sign-out). Shared widgets: `AuthTextField`, `ErrorBanner`, `GoogleSignInButton` (custom-painted "G"); validators in `lib/core/validators.dart`.
- **AuthService** (`lib/services/auth_service.dart`): signUpWithEmail (display_name in `data` for the DB trigger), signInWithEmail, signInWithGoogle (`signInWithOAuth` → external browser → `splitbot://auth-callback`), resetPassword, updatePassword, signOut (unregisters FCM token first).
- **PushService** (`lib/services/push_service.dart`): guarded `Firebase.initializeApp()` — logs and disables push when Firebase config files are absent, app runs fine. Requests permission (iOS + Android 13+), registers/refreshes FCM token into `device_tokens` (PK `(user_id, fcm_token)`; backend migration owns the table) only while signed in; deletes the row on sign-out. Top-level `@pragma('vm:entry-point')` background handler + foreground stub.
- **Deep link** `splitbot://auth-callback` registered: AndroidManifest intent-filter + iOS `CFBundleURLTypes`. Android also declares `POST_NOTIFICATIONS`; iOS Info.plist has `UIBackgroundModes: remote-notification`.
- **Gradle:** google-services plugin lines are present but **commented** (`TODO(firebase-provisioning)`) in `android/settings.gradle.kts` + `android/app/build.gradle.kts` — the plugin hard-fails without `google-services.json`. `flutterfire configure` deliberately not run.
- **Provisioning guide:** `frontend/SETUP_AUTH_PUSH.md` (Supabase project, Google OAuth client, redirect URLs, Firebase apps, APNs, dart-defines).
- Flutter project `splitbot` created in `frontend/` (org `com.splitbot`), **platforms: android + ios only**. Flutter 3.44.6 / Dart 3.12.2 at creation time.
- Flutter project `splitbot` created in `frontend/` (org `com.splitbot`), **platforms: android + ios only**. Flutter 3.44.6 / Dart 3.12.2 at creation time.
- Dependency: `supabase_flutter ^2.16.0` (resolved 2.16.0; transitively `supabase 2.14.0`).
- App shell in `lib/main.dart`: `CupertinoApp` + `CupertinoTabScaffold` with tabs **Groups | Activity | Account**. Groups tab shows the `GroupsScreen` stub; Activity/Account are inline placeholders.
- Supabase bootstrap: `SupabaseService.init()` (`lib/services/supabase_service.dart`) is a **no-op until credentials exist** — placeholders live in `lib/core/env.dart` as `String.fromEnvironment` with empty defaults (use `--dart-define`). No real credentials anywhere.
- Dependencies: `supabase_flutter ^2.16.0`, `firebase_core ^4.12.0`, `firebase_messaging 16.4.1` (pinned — see Gotchas).
- Stub structure: `lib/core/` (env, theme, validators), `lib/models/models.dart` (barrel with schema mapping notes), `lib/services/` (supabase_service, realtime_service stub with v2 API notes, auth_service, push_service), `lib/screens/` (groups, group_dashboard, expenses, add_expense, settle_up — Cupertino stubs; account + auth/* are real), `lib/widgets/widgets.dart` (barrel, now exporting the auth widgets).
- Verification: `flutter analyze` — no issues; `flutter test` — 4 widget tests passing (not-configured gate, tab shell, welcome buttons, sign-up inline validation). `flutter build apk` NOT run this session (Firebase config absent is fine for analyze/test; APK build untested since firebase deps landed).
- Docs: this file, `CLAUDE.md`, `DESIGN.md`, `SETUP_AUTH_PUSH.md`.
- Not yet: models, data fetching, realtime wiring, state management, groups/expenses screens; native google_sign_in; any cloud provisioning.
- **2026-07-14 update:** Supabase is now live (project `hgizswsfnbzdlytchfss`, provisioned via MCP from the backend/orchestrator side). `lib/core/env.dart` bakes the real URL + publishable key (`sb_publishable_...`) in as `String.fromEnvironment` defaults, so `flutter run`/`flutter test` work with no `--dart-define`. **`env.dart` is now gitignored** (holds real project values) — `lib/core/env.dart.example` is the committed template with empty placeholders; copy it to `env.dart` on a fresh clone (or rely on `--dart-define`). Note: an earlier commit pushed `env.dart` with the real publishable key before it was gitignored — left as-is in history since publishable keys are meant to be public (RLS is the actual protection); not force-pushed/rewritten.

## Decision Log

| Date | Decision | Why |
| :-- | :-- | :-- |
| 2026-07-13 | **Auth = email+password (confirm-first) + Google OAuth** via Supabase Auth; deep link locked to `splitbot://auth-callback` | Resolves open decision #2 (PRD FR-18 said phone/email OTP; email+password+Google is simpler on free tier and matches the WhatsApp-first product — phone identity comes from WhatsApp, not auth). |
| 2026-07-13 | Google sign-in = **web OAuth via deep link now** (`signInWithOAuth` + external browser); **native `google_sign_in` + `signInWithIdToken` = documented future upgrade**, not implemented | Web flow needs only ONE (web) OAuth client and zero native config — right for pre-provisioning. Native flow needs per-platform client IDs + SHA-1; steps noted in `SETUP_AUTH_PUSH.md`. |
| 2026-07-13 | Sign-up passes `display_name` in `signUp(data:)` | The backend DB trigger maps `auth.users.raw_user_meta_data->>'display_name'` → `users.display_name`. |
| 2026-07-13 | FCM tokens: upsert to `device_tokens` (PK `(user_id, fcm_token)`) only while signed in; **delete the row BEFORE `auth.signOut()`** | Table contract agreed with the backend agent; RLS would reject the delete after the session is revoked. |
| 2026-07-13 | `PushService.init` wraps `Firebase.initializeApp()` in try/catch and disables push when config is absent; google-services gradle plugin ships **commented** | No Firebase project exists; the gradle plugin hard-fails without `google-services.json`, and analyze/test/build must stay green pre-provisioning. |
| 2026-07-13 | App theme switched to brightness-less `AppTheme.adaptive` | The old `theme: AppTheme.light` pinned light mode; DESIGN.md requires system light/dark to both work. |
| 2026-07-13 | **Cupertino-first, iOS-native design language on BOTH platforms** (not platform-adaptive Material/Cupertino split) | Owner explicitly wants the app coupled to iOS-native UI elements and feel; one design system keeps a friends-circle app consistent and small. Use `.adaptive` constructors where they exist. Full rules in `DESIGN.md`. |
| 2026-07-13 | `supabase_flutter` v2 (2.16.0) as the only backend SDK dependency for now | Per root ARCHITECTURE.md stack lock; app talks to Supabase directly (PostgREST + Realtime + Auth) under RLS. |
| 2026-07-13 | Platforms: **android + ios only** (`flutter create --platforms=android,ios`) | Distribution is sideloaded APK + iOS; no web/desktop targets in v1. |
| 2026-07-13 | Supabase credentials via `String.fromEnvironment` (`--dart-define`) with empty-string placeholders in `lib/core/env.dart`; init skipped when unconfigured | No secrets in repo; scaffold runs before Supabase is provisioned. |
| 2026-07-13 | `Supabase.initialize` called with `publishableKey:` (not the deprecated `anonKey:` param) | supabase_flutter 2.16 deprecated `anonKey`; legacy anon JWTs still work as the value. |
| 2026-07-13 | State management **NOT chosen** (Riverpod vs Provider vs Bloc) | Deliberately deferred — see Open Decisions. Stubs stay plain widgets until decided. |

## Open Decisions

1. **State management** — Riverpod vs Provider vs Bloc (root MEMORY.md open decision #3). Decide at Phase 3 start, before building real screens. Until then, do not add any of them. (The auth flow deliberately uses plain StatefulWidgets + the Supabase auth stream.)
2. ~~Auth flow UX~~ — **decided 2026-07-13**: email+password (confirm-first) + Google OAuth (see Decision Log). Remaining sub-question: the `auth.users` → `users.auth_user_id` mapping trigger lives in the backend migrations — verify it once Supabase is provisioned.
3. **Brand tint** — currently `CupertinoColors.activeGreen`; confirm with owner.
4. **Activity tab scope** — cross-group feed vs per-group only; PRD lists no explicit activity-feed FR, tab may become search/history.
5. **Expense detail screen** — currently planned inside `expenses_screen.dart` flow; split into its own file when built.

## Gotchas

- **`firebase_messaging` 16.4.2 is a broken publish** — it does `show FirebasePlugin` from `firebase_core_platform_interface`, but the latest published interface (7.1.0) only has `FirebasePluginPlatform`, so every build/test fails to compile. Pinned to `16.4.1` in pubspec.yaml (which correctly extends `FirebasePluginPlatform`). Re-check on the next firebase_messaging release before unpinning.
- **google-services gradle plugin hard-fails when `google-services.json` is missing** — that's why its two lines ship commented (`TODO(firebase-provisioning)` in `android/settings.gradle.kts` + `android/app/build.gradle.kts`). Without the plugin the app still builds; `Firebase.initializeApp()` then throws at runtime and `PushService` catches it and disables push.
- **Don't pin `brightness` in the app-level `CupertinoThemeData`** — the original scaffold's `AppTheme.light` locked the app to light mode. Use `AppTheme.adaptive` (no brightness) so `CupertinoDynamicColor`s resolve from the system setting.
- **Sign-out ordering matters for push:** the `device_tokens` delete must happen while the JWT is still valid (RLS). `AuthService.signOut()` already does this — don't call `auth.signOut()` directly from UI.
- **Widget tests run unconfigured** — they must never tap a code path that reaches `Supabase.instance` (throws `StateError` when uninitialized). Client-side validation runs before any network call, which is what makes the sign-up validation test safe.
- **CONCEPT.MD (root) realtime snippet is outdated** — it uses `channel().on(RealtimeListenTypes.postgresChanges, ChannelFilter(...))`, which does not exist in supabase_flutter v2. Use `channel.onPostgresChanges(event:, schema:, table:, filter:, callback:).subscribe()`; template kept in `lib/services/realtime_service.dart`. Remove channels on dispose.
- **`anonKey:` is deprecated** in supabase_flutter 2.16 (`deprecated_member_use` lint) — use `publishableKey:`.
- **Never put the service-role key in this app** — anon/publishable key only (root NFR-3). RLS is the security boundary for the client.
- Realtime requires the tables to be in the `supabase_realtime` publication — enable Realtime for `expenses`/`settlements` in the Supabase dashboard when provisioning, or subscriptions will silently receive nothing.
- NUMERIC columns arrive via PostgREST as JSON numbers/strings — don't do split arithmetic with accumulated `double`s (PRD NFR-2); client-side validation of EXACT/PERCENT sums must mirror backend rules.
- `flutter create` was run with the folder already containing nothing — it requires an empty/compatible directory; keep that in mind if ever re-running platform scaffolding.

## Progress Journal

- **2026-07-13 (auth + push session)** — Built the full signed-out flow against placeholders: `AuthGate` in main.dart (not-configured screen / auth flow / tab shell, driven by `onAuthStateChange`, `passwordRecovery` → new-password sheet); `lib/screens/auth/` (welcome with branding-guidelines Google button + custom-painted "G", sign-up with inline validation and "check your email" state, log-in, forgot/new password); real Account tab (profile + action-sheet sign-out); `AuthService` + `PushService` (guarded Firebase init, `device_tokens` upsert/delete lifecycle, bg/fg handlers); deep link `splitbot://auth-callback` in AndroidManifest + Info.plist; `POST_NOTIFICATIONS` + `UIBackgroundModes`; google-services gradle lines added commented; `SETUP_AUTH_PUSH.md` provisioning checklist; theme made brightness-adaptive. Pinned `firebase_messaging 16.4.1` (16.4.2 publish is broken — see Gotchas). `flutter analyze` clean; 4/4 widget tests green. Next: provision Supabase/Google/Firebase per SETUP_AUTH_PUSH.md, then state-management decision and real Groups screens.
- **2026-07-13** — Frontend scaffolded: `flutter create` (android+ios, org com.splitbot, project `splitbot`); added supabase_flutter 2.16.0; replaced counter app with Cupertino tab shell (Groups/Activity/Account); created core/env + theme, models & widgets barrels, supabase + realtime service stubs, five Cupertino screen stubs; smoke test replaces the counter test; `flutter analyze` clean, tests pass. Wrote `CLAUDE.md`, `DESIGN.md` (Cupertino-first direction + FR-16 screen inventory), and this file. Next: state-management decision, then auth + groups list against a provisioned Supabase project.
