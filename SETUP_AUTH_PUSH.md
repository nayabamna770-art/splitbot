# SETUP_AUTH_PUSH — Provisioning checklist (Auth + Push)

Owner checklist to take the frontend from "code-complete against placeholders" to working auth and push.

**Status as of 2026-07-14:** Supabase (§1), Android signing (§0), Google OAuth (§2), and Firebase (§3) are all done. Auth is **Google-only** — email/password sign-up/log-in/forgot-password was removed the same day (friends-circle app doesn't need a second identity path); see `frontend/MEMORY.md` Decision Log. Only iOS APNs (§3, needs a Mac) remains open.

App identifiers (already baked into the project — use these everywhere below):

| Platform | Id |
| :-- | :-- |
| Android `applicationId` | `com.splitbot.splitbot` (android/app/build.gradle.kts) |
| iOS bundle id | `com.splitbot.splitbot` (Runner target) |
| Auth deep link | `splitbot://auth-callback` (scheme `splitbot`, host `auth-callback`) |

---

## 0. Android app signing ✅ (done 2026-07-14)

A release keystore was generated and wired into Gradle — needed now because Google's OAuth Android client type and Firebase's Android app both key off your app's signing certificate fingerprint (SHA-1/SHA-256).

- **Keystore:** `android/app/upload-keystore.jks` (PKCS12, alias `splitbot`, 10000-day validity). **Gitignored — exists only on this machine.** Back it up somewhere durable (password manager / secure storage): if it's lost, you can never update an app already published under it.
- **Credentials:** `android/key.properties` (gitignored) — `storePassword`/`keyPassword` (random-generated, PKCS12 requires them equal) + `keyAlias=splitbot` + `storeFile=upload-keystore.jks`.
- **Gradle wiring:** `android/app/build.gradle.kts` reads `key.properties` at configure time and defines a `release` signing config; falls back to the debug key (with a build warning) if `key.properties` is absent, so a fresh clone without the keystore still builds.
- **Verified:** `./gradlew :app:signingReport` — `BUILD SUCCESSFUL`, release variant correctly resolves to `upload-keystore.jks`.

**Fingerprints** (add BOTH to the Google OAuth Android client and to Firebase's Android app — debug is used by every `flutter run` during development, release is used by `flutter build apk/appbundle --release`):

| Variant | SHA-1 | SHA-256 |
| :-- | :-- | :-- |
| debug | `A8:2C:F9:86:87:54:8E:37:F4:51:07:69:0A:35:DA:8E:C0:4D:DA:8A` | `58:B8:28:15:C6:10:77:4A:8E:1F:32:66:73:2B:99:10:62:25:B6:E1:6C:EC:9A:3C:D4:7E:82:3B:1A:50:11:C0` |
| release | `F0:2F:B1:45:16:6C:7B:B3:F2:CF:7D:B3:C5:D5:A4:CC:59:E8:F9:85` | `13:76:41:0F:75:12:13:D2:1C:F2:0E:52:95:DA:B0:3F:D6:A2:91:BB:33:1E:62:82:EE:D5:DA:7D:0E:75:C8:D4` |

> Re-derive any time with `cd android && ./gradlew :app:signingReport`. The debug fingerprint is machine-specific (`~/.android/debug.keystore`) — a teammate's debug builds will have a *different* SHA-1 and need to be added separately if they'll test Google sign-in locally.

## 1. Supabase project (Auth backbone) ✅ (done 2026-07-14, via Supabase MCP)

Project `hgizswsfnbzdlytchfss` is live at `https://hgizswsfnbzdlytchfss.supabase.co`. Migrations 001–003 applied (schema, auth trigger + RLS + device_tokens, security hardening). Both keys are already wired in — `backend/.env` has the secret key, `frontend/lib/core/env.dart` bakes in the URL + publishable key as defaults (see root MEMORY.md and `frontend/lib/core/env.dart.example` for the template). Remaining steps below are Auth-provider-specific, not project creation:

1. **Redirect URLs** (Authentication → URL Configuration → Redirect URLs): add exactly

   ```
   splitbot://auth-callback
   ```

   Without this, Google OAuth cannot return to the app. (Optionally set Site URL to the same value; there is no web app.) The Email provider does not need to be enabled — auth is Google-only.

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

## 3. Firebase project (FCM push) ✅ mostly done (2026-07-14, via browser — CLI login was broken)

Firebase was added to the **same** GCP project as the OAuth client (`nice-mix-473711-c8`, console name "My First Project") rather than creating a new one — the account had hit its Firebase project-creation limit, and "Add Firebase to an existing Google Cloud project" sidesteps that. Analytics was left disabled (not needed for push).

Done:
- **Android** app registered: package `com.splitbot.splitbot`. `google-services.json` downloaded and placed at `frontend/android/app/google-services.json` (gitignored). Both SHA-1 fingerprints (debug + release, from §0 above) added under Project Settings → your apps → SplitBot (Android) → SHA certificate fingerprints.
- **iOS** app registered: bundle id `com.splitbot.splitbot`. `GoogleService-Info.plist` downloaded and placed at `frontend/ios/Runner/GoogleService-Info.plist` (gitignored).
- **Android Gradle:** both `com.google.gms.google-services` lines uncommented and bumped to the console's current version (**4.5.0**, was a stale 4.4.3 placeholder) — `android/settings.gradle.kts` and `android/app/build.gradle.kts`. Verified: `./gradlew :app:assembleDebug` → BUILD SUCCESSFUL.
- **`flutterfire configure` was skipped, on purpose:** the Firebase CLI's cached login was stale/broken (401 on token refresh, survived several `firebase login` attempts) and manual re-login was blocked in this environment, so provisioning went through the Firebase console UI in the browser instead. This does NOT need `lib/firebase_options.dart` — `PushService.init()` already calls `Firebase.initializeApp()` with **no explicit options**, which uses the native `google-services.json`/`GoogleService-Info.plist` config files directly. That's a fully supported, equally correct alternative to the FlutterFire-CLI-generated `DefaultFirebaseOptions` path — just less convenient if you ever need multiple Firebase environments (dev/staging/prod), which this project doesn't have. If the CLI login gets fixed later, `flutterfire configure` can still be run and `push_service.dart`'s TODO comment shows the one-line switch.

Still open:
- **iOS APNs (push won't work without this):**
   - Apple Developer portal → Keys → create an **APNs Auth Key** (.p8), note Key ID + Team ID.
   - Firebase console → Project settings → Cloud Messaging → iOS app → upload the .p8 with Key ID/Team ID.
   - In Xcode, Runner target → Signing & Capabilities → add the **Push Notifications** capability (creates/updates `Runner.entitlements` with `aps-environment`) — requires a paid Apple Developer account. `UIBackgroundModes: remote-notification` is already in Info.plist.
5. Notification permission is requested at runtime by `PushService.registerToken()` (covers iOS prompt and Android 13+ `POST_NOTIFICATIONS`, which is already declared in the manifest). Tokens are upserted into `device_tokens` only while signed in and deleted on sign-out.

## 4. Running with real credentials

Supabase URL + publishable key are already baked into `lib/core/env.dart` as defaults (gitignored — copy `lib/core/env.dart.example` on a fresh clone if it's missing), so plain `flutter run` / `flutter build apk` work with no flags. `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` still overrides those defaults if you ever need to point a build at a different (staging/prod) Supabase project.

Without valid credentials the app boots to a friendly "SplitBot isn't set up yet" screen (no crash); with them, the auth gate drives Welcome → sign-up/log-in/Google → tab shell.

## 5. Post-provisioning smoke test (passed 2026-07-14 on a real device)

1. `flutter run` → Welcome screen appears.
2. "Continue with Google" → browser → account picker → bounced back into the app via `splitbot://auth-callback`, signed in, tab shell shown. Confirmed a `public.users` row is created by the trigger.
3. Check logs for `PushService: token registered for <public.users.id>` (NOT the auth user id — see the RLS bug noted in MEMORY.md), and confirm a row in `device_tokens`.
4. Log out (Account tab) → confirm the `device_tokens` row is gone → back at Welcome screen.
