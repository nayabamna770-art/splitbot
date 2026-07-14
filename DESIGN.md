# DESIGN.md — SplitBot Frontend UI/UX Direction

**Status:** v1 direction, set 2026-07-13 by the owner. Binding for all UI work in `frontend/`.

---

## 1. Core direction: iOS-native look and feel

The app must **couple to iOS-native UI elements and feel**. The design language is **Cupertino**, not Material. Concretely:

- **Bottom navigation:** `CupertinoTabScaffold` + `CupertinoTabBar` (already in `lib/main.dart`) — translucent iOS-style tab bar, not Material `NavigationBar`.
- **Navigation bars:** `CupertinoSliverNavigationBar` with **large titles** that collapse on scroll for top-level screens; `CupertinoNavigationBar` for pushed detail screens.
- **Navigation transitions & gestures:** `CupertinoPageRoute` everywhere so the iOS **edge-swipe-back gesture** and slide transition work. `CupertinoTabView` provides per-tab navigation stacks with preserved state.
- **Context menus:** `CupertinoContextMenu` for long-press actions on rows (e.g. expense row → View / Edit / Delete).
- **Action sheets & dialogs:** `showCupertinoModalPopup` + `CupertinoActionSheet` for choices (delete confirmation, settle-up confirm); `CupertinoAlertDialog` for alerts.
- **Pickers & form controls:** `CupertinoPicker`/`CupertinoDatePicker` (wheel style), `CupertinoSwitch`, `CupertinoTextField`, `CupertinoSegmentedControl`/`CupertinoSlidingSegmentedControl` (split-strategy selector), `CupertinoListSection.insetGrouped` + `CupertinoListTile` for grouped settings-style lists.
- **Iconography:** `CupertinoIcons` (SF-Symbols-like) exclusively. No `Icons.*` Material glyphs in UI.
- **Refresh:** `CupertinoSliverRefreshControl` for pull-to-refresh.
- **Typography & spacing:** respect iOS conventions — default Cupertino text theme (SF Pro on iOS), 16pt horizontal screen margins, inset-grouped list styling, generous tap targets (≥44pt). Support light **and** dark mode via `CupertinoThemeData` (`lib/core/theme.dart`).

## 2. Cross-platform strategy (the tradeoff, decided)

Two options were considered:

1. **Platform-adaptive:** Material on Android, Cupertino on iOS (double the UI code paths and testing surface).
2. **Cupertino-first everywhere:** one iOS-native design language on both platforms.

**Chosen: Cupertino-first on both platforms.** The owner wants the iOS feel, the audience is a small friends circle, and one design system keeps the app consistent and the codebase small. The app remains fully **functional** on Android — Cupertino widgets render and behave fine there; it just looks iOS-styled, which is the intent.

Rules that follow:

- Root widget is `CupertinoApp` (already so). Where a Material-only capability is genuinely needed, wrap locally with a minimal `Material`/`Theme` ancestor rather than switching the app shell.
- Prefer **`.adaptive` constructors where they exist** (`Switch.adaptive`, `CircularProgressIndicator.adaptive`, `AlertDialog.adaptive`, etc.) when a widget is used in a rare Material context — they resolve to the Cupertino look on iOS and keep Android graceful.
- Android-specific accommodations allowed: honor the system back gesture/button (Cupertino routes already pop), keyboard behavior, and edge-to-edge insets. Do not "Materialize" screens for Android.

## 3. Screen inventory (PRD FR-16) and tab mapping

Tab structure (in `lib/main.dart`): **Groups | Activity | Account**.

| Screen (PRD FR-16) | File | Where it lives | Key Cupertino elements |
| :-- | :-- | :-- | :-- |
| Group list | `lib/screens/groups_screen.dart` | **Groups tab root** | Sliver nav bar (large title "Groups"), inset-grouped list, per-group net-balance line, pull-to-refresh |
| Group dashboard — balances + **simplified debts** | `lib/screens/group_dashboard_screen.dart` | Pushed from group list | Nav bar with group name, balance list (green = owed to you, red = you owe), "suggested settlements" section (computed on read, per ARCHITECTURE.md §4), buttons to Add Expense / Settle Up; live-updates via Realtime (FR-17) |
| Expense list | `lib/screens/expenses_screen.dart` | Pushed from dashboard (or dashboard segment) | Grouped-by-date list, `CupertinoSliverRefreshControl`, `CupertinoContextMenu` per row (view/edit/delete) |
| Expense detail | part of `expenses_screen.dart` flow (split out when built) | Pushed from expense list | Split breakdown per member, origin badge (WhatsApp vs app), edit/delete via action sheet |
| Add/edit expense — **all 5 split strategies** | `lib/screens/add_expense_screen.dart` | Modal (full-screen sheet) from dashboard/expense list | `CupertinoTextField` (amount/description), payer + participant pickers, `CupertinoSlidingSegmentedControl` for EQUAL / EXACT / PERCENT / SHARES / ADJUSTMENT with per-strategy input UI and live validation (EXACT sums to total, PERCENT to 100) |
| Settle-up flow | `lib/screens/settle_up_screen.dart` | Modal from dashboard, pre-filled from a suggested settlement | Debtor/creditor pickers, amount field, `CupertinoActionSheet` confirm; records only — no money movement |
| Activity feed (bot + app events) | Activity tab root (placeholder in `main.dart` for now) | **Activity tab** | Large-title list of recent expenses/settlements across groups, realtime-fed |
| Account / profile & auth | `lib/screens/account_screen.dart` | **Account tab** | Inset-grouped profile list (name/email), destructive Sign Out tile with `CupertinoActionSheet` confirm |

### 3b. Auth flow (built 2026-07-13)

The signed-out experience. `AuthGate` in `main.dart` listens to `onAuthStateChange`: signed-out → this flow, signed-in → tab shell, env unconfigured → `NotConfiguredScreen` (friendly, non-crashing). All screens: 24pt horizontal padding, full-width 50pt pill buttons (25pt radius), `SingleChildScrollView` padded by `MediaQuery.viewInsets` for keyboard, light + dark via dynamic `CupertinoColors`.

| Screen | File | Notes |
| :-- | :-- | :-- |
| Welcome / landing | `lib/screens/auth/welcome_screen.dart` | Identity block (tinted SF-style glyph, app name 40pt bold, tagline), bottom-pinned actions: Google button (branding-guidelines style, custom-painted "G", light/dark variants), filled "Sign up with email", plain "Log in" |
| Email sign-up | `lib/screens/auth/sign_up_screen.dart` | Display name + email + password + confirm; inline per-field validation (`lib/core/validators.dart`), `ErrorBanner` for server errors, loading state, swaps to a "Check your email" state post-signUp (confirm-first flow) |
| Email log-in | `lib/screens/auth/log_in_screen.dart` | Email + password, error banner, "Forgot password?" link |
| Forgot password | `lib/screens/auth/forgot_password_screen.dart` | Sends `resetPasswordForEmail` with deep-link redirect; "Reset link sent" state |
| New password | `lib/screens/auth/new_password_screen.dart` | Full-screen sheet presented by `AuthGate` on the `passwordRecovery` deep-link event; `updateUser` |
| Not configured | `lib/screens/not_configured_screen.dart` | Shown when `Env.isConfigured` is false — instructions instead of a crash |

Shared auth widgets (exported from `lib/widgets/widgets.dart`): `AuthTextField` (rounded `CupertinoTextField` + inline error), `ErrorBanner` (animated red banner), `GoogleSignInButton` (+ `_GoogleLogoPainter`).

## 4. Visual notes

- **Tint color:** `CupertinoColors.activeGreen` (money app; see `lib/core/theme.dart`). Revisit if the owner picks a brand color.
- **Balance semantics:** positive (owed to you) = system green; negative (you owe) = system red; settled/zero = secondary label color. Use `CupertinoColors` dynamic variants so dark mode is free.
- **Empty states:** icon (`CupertinoIcons`) + one-line hint + primary action, centered.
- **Amounts:** always currency-formatted with the group's currency; never render raw doubles.
