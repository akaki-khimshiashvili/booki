# Google sign-in setup

Booki signs in with Google **natively**: the system account picker (Credential Manager on Android, Google's sheet on iOS) returns a Google ID token, and the app exchanges it with Supabase (`signInWithIdToken`). There's no browser redirect and no deep link.

Google only issues a token to an app it recognizes. An Android app is recognized by its **package name plus the SHA-1 of the key that signed the build**, and an iOS app by its **bundle ID**. A debug build, a release build and a Play Store build are each signed with a different key, so **each one's SHA-1 has to be registered**. Most "works in debug but not in release" problems come from a missing SHA-1.

You need four things:

| Where | What |
| --- | --- |
| Google Cloud Console | 1 **Web** client, 1 **iOS** client, 1 **Android** client per signing key |
| Supabase dashboard | Google provider on, Web + iOS client IDs |
| `.env` | `GOOGLE_WEB_CLIENT_ID` |
| `ios/Flutter/GoogleSignIn.xcconfig` | iOS client ID + reversed client ID |

---

## 1. Google Cloud Console

In [console.cloud.google.com](https://console.cloud.google.com), open your project and go to **APIs & Services**.

1. **OAuth consent screen**: app name, support email, and the scopes `email`, `profile` and `openid`. Before launch, publish the app ("In production"). While it's in "Testing", only listed test users can sign in.
2. **Credentials → Create credentials → OAuth client ID**, three types:

   **Web application.** This is the client Supabase verifies tokens for, and it's what `serverClientId` means in the app. Don't add any redirect URIs. Note its **Client ID** and **Client secret**.

   **iOS.** Bundle ID: the app's `PRODUCT_BUNDLE_IDENTIFIER` (Xcode → Runner → Signing & Capabilities). Note its **Client ID** and the **iOS URL scheme** (the reversed client ID).

   **Android.** Create **one per signing key**, all with the package name `com.example.booki` (from `applicationId` in `android/app/build.gradle.kts`):

   | Build | Where its SHA-1 comes from |
   | --- | --- |
   | Debug (`flutter run`) | each developer's debug keystore (see below) |
   | Release / upload key | `android/key.properties` keystore (see below) |
   | Play Store installs | Play Console → **Test and release → App integrity → App signing key certificate** |

   Get the SHA-1s for debug and release from the `android` folder:
   ```
   cd android
   ./gradlew signingReport
   ```
   Look for `Variant: debug` and `Variant: release`. Every developer's debug keystore is different, so each developer who runs the app needs their debug SHA-1 registered. Either share one `debug.keystore`, or add an Android client for each of them.

> ⚠️ `com.example.*` package names can't be published to the Play Store. If you change `applicationId` before launch, register the Android clients for the new package name (and update the iOS bundle ID / iOS client the same way).

## 2. Supabase dashboard

**Authentication → Sign In / Providers → Google**:

- **Enable Sign in with Google**: on
- **Client IDs**: `WEB_CLIENT_ID,IOS_CLIENT_ID` (comma-separated, web first). Android tokens are issued for the web client, so the Android client IDs don't go here.
- **Client Secret**: the web client's secret
- **Skip nonce checks**: **off**. The app sends a nonce on both platforms.

Leave automatic account linking at its default. The app itself makes sure one email maps to one sign-in method (see "Existing accounts" below).

## 3. The app

**`.env`** (project root). This one is public, so it's safe to bundle:
```env
GOOGLE_WEB_CLIENT_ID=1234567890-xxxx.apps.googleusercontent.com
```

**iOS**: copy `ios/Flutter/GoogleSignIn.xcconfig.example` to `ios/Flutter/GoogleSignIn.xcconfig` (git-ignored) and fill in the iOS client ID and reversed client ID. `Info.plist` reads both values from there.

**Android release signing**: copy `android/key.properties.example` to `android/key.properties` (git-ignored) and point it at your upload keystore. Without that file, release builds are signed with the debug key, and Google sign-in fails on them unless that debug SHA-1 is registered.

Then restart the app fully. Hot reload doesn't re-read `.env` or native config.

---

## How it behaves

- **New Google user**: the account is created and the name comes from Google. The app then asks for a **mobile number** before anything else. It asks every account without one, including older email accounts. The database also refuses a booking from an account with no phone on file.
- **Existing accounts**: one email maps to one account, shared with the partner app (same Supabase project).
  - Google on an email that already has an account (a diner's, or one made in booki-partner): signs into **that same account**. Supabase links the Google identity to it, because Google has verified the email. The user keeps the same id, bookings and partner role, and the password keeps working in both apps.
  - Email log-in, sign-up or "forgot password" on an account that only has Google (no password): *"registered with Google"*, plus a **Continue with Google** button.
  - Sign-up with an email that already has a password account: *"already exists, log in instead"*.
  - Unconfirmed sign-ups don't count, so someone who signs up with another person's email but never confirms it can't lock the real owner out.
  - Partner staff accounts made with a username have a generated internal email, so they can't use Google. They keep logging in with username and password.

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| Android: account picker closes, nothing happens (debug console says "canceled") | This build's SHA-1 / package name isn't registered as an Android client, or `GOOGLE_WEB_CLIENT_ID` isn't the **web** client ID |
| Works with `flutter run`, fails in release / from the Play Store | Release or Play App Signing SHA-1 not registered |
| "Google sign-in isn't available right now" | `GOOGLE_WEB_CLIENT_ID` missing from `.env`, or iOS `GoogleSignIn.xcconfig` missing |
| Supabase error "Unacceptable audience" | Client ID missing from the Supabase **Client IDs** list |
| Supabase error about the nonce | **Skip nonce checks** turned on, or an old Google SDK session. Sign out and in again |
