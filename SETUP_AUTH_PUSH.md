# SETUP_AUTH_PUSH — Provisioning checklist (Auth + Push)

Owner checklist to take the frontend from "code-complete against placeholders" to working auth and push. **Nothing in this file is done yet** — no Supabase project, no Google OAuth client, no Firebase project exists as of 2026-07-13.

App identifiers (already baked into the project — use these everywhere below):

| Platform | Id |
| :-- | :-- |
| Android `applicationId` | `com.splitbot.splitbot` (android/app/build.gradle.kts) |
| iOS bundle id | `com.splitbot.splitbot` (Runner target) |
| Auth deep link | `splitbot://auth-callback` (scheme `splitbot`, host `auth-callback`) |

---

## 1. Supabase project (Auth backbone)

1. Create a project at <https://supabase.com/dashboard> (free tier). Note:
   - **Project URL** — `https://<project-ref>.supabase.co`
   - **Publishable key** (Project Settings → API Keys; new projects issue `sb_publishable_...`). This is the value for `SUPABASE_ANON_KEY`. **Never** the `service_role`/secret key.
2. **Email provider** (Authentication → Sign In / Up → Email): keep it enabled and keep **"Confirm email" ON** — the sign-up screen is built for the confirm-first flow (it shows a "check your email" state when `signUp` returns no session).
3. **Redirect URLs** (Authentication → URL Configuration → Redirect URLs): add exactly

   ```
   splitbot://auth-callback
   ```

   Without this, Google OAuth, the email-confirm link, and the password-reset link cannot return to the app. (Optionally set Site URL to the same value; there is no web app.)
4. Apply the backend migrations (`backend/migrations/`, via SQL editor or CLI) — they create `users` (with `auth_user_id`), the sign-up trigger that consumes `raw_user_meta_data->>'display_name'`, and the `device_tokens` table the push service writes to:
   `device_tokens(user_id uuid, fcm_token text, platform text, updated_at timestamptz, PRIMARY KEY (user_id, fcm_token))` with RLS.

## 2. Google OAuth (for "Continue with Google")

1. In Google Cloud Console (<https://console.cloud.google.com>): create/select a project → **APIs & Services → OAuth consent screen** → External, add the app name + your email, publish (test mode is fine for a friends circle but requires listing test users).
2. **Credentials → Create credentials → OAuth client ID → Web application** (yes, *Web* — the app uses Supabase's hosted OAuth flow, not native sign-in). Set **Authorized redirect URI** to exactly:

   ```
   https://<project-ref>.supabase.co/auth/v1/callback
   ```

3. In Supabase (Authentication → Sign In / Up → Google): enable, paste the **Client ID** and **Client Secret**.
4. That's it for the current implementation. The app calls
   `signInWithOAuth(OAuthProvider.google, redirectTo: 'splitbot://auth-callback', authScreenLaunchMode: LaunchMode.externalApplication)` — external browser → Supabase → deep link back into the app. The deep link is already registered (AndroidManifest intent-filter + iOS `CFBundleURLTypes`).

> **Future upgrade (documented, not implemented):** native `google_sign_in` + `supabase.auth.signInWithIdToken` skips the browser round-trip and shows the native account sheet. It additionally needs Android (SHA-1-bound) and iOS OAuth client IDs. Tracked in frontend/MEMORY.md → Decision Log.

## 3. Firebase project (FCM push)

1. Create a project at <https://console.firebase.google.com> (Analytics optional). Add two apps:
   - **Android** app with package name `com.splitbot.splitbot` → download **`google-services.json`** → place at `frontend/android/app/google-services.json`.
   - **iOS** app with bundle id `com.splitbot.splitbot` → download **`GoogleService-Info.plist`** → add to `frontend/ios/Runner/` **via Xcode** (File → Add Files to "Runner", ensure Runner target membership).
2. Run the FlutterFire CLI from `frontend/` (this was deliberately **not** run — it needs the real project):

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --platforms=android,ios
   ```

   This generates `lib/firebase_options.dart`. Then switch `PushService.init()` to
   `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` — the exact TODO is in `lib/services/push_service.dart`.
3. **Android Gradle:** uncomment the two `com.google.gms.google-services` lines (marked `TODO(firebase-provisioning)`):
   - `android/settings.gradle.kts` → `id("com.google.gms.google-services") version "4.4.3" apply false`
   - `android/app/build.gradle.kts` → `id("com.google.gms.google-services")`

   They ship commented because the plugin **fails the build** when `google-services.json` is missing. Until uncommented, the app builds and runs; `PushService` logs "Firebase not configured" and disables push.
4. **iOS APNs (push won't work without this):**
   - Apple Developer portal → Keys → create an **APNs Auth Key** (.p8), note Key ID + Team ID.
   - Firebase console → Project settings → Cloud Messaging → iOS app → upload the .p8 with Key ID/Team ID.
   - In Xcode, Runner target → Signing & Capabilities → add the **Push Notifications** capability (creates/updates `Runner.entitlements` with `aps-environment`) — requires a paid Apple Developer account. `UIBackgroundModes: remote-notification` is already in Info.plist.
5. Notification permission is requested at runtime by `PushService.registerToken()` (covers iOS prompt and Android 13+ `POST_NOTIFICATIONS`, which is already declared in the manifest). Tokens are upserted into `device_tokens` only while signed in and deleted on sign-out.

## 4. Running with real credentials

Supabase credentials are compile-time defines (no secrets in the repo):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_...
```

Same flags for `flutter build apk --release` / `flutter build ipa`. Convenient alternative: put them in a git-ignored `dart_defines.json` and use `--dart-define-from-file=dart_defines.json`.

Without the defines the app boots to a friendly "SplitBot isn't set up yet" screen (no crash); with them, the auth gate drives Welcome → sign-up/log-in/Google → tab shell.

## 5. Post-provisioning smoke test

1. `flutter run` with the two dart-defines → Welcome screen appears.
2. Email sign-up → "Check your email" → tap link (opens `splitbot://auth-callback`) → log in → tab shell.
3. "Continue with Google" → browser → account picker → bounced back into the app, signed in.
4. Log out (Account tab) and use "Forgot password?" → email link → app opens the New Password sheet.
5. With Firebase configured: check logs for `PushService: token registered`, and confirm a row in `device_tokens`; sign out and confirm the row is gone.
