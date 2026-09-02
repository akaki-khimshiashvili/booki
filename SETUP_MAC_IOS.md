# 🍎 Booki — Setup Guide for macOS & iOS

This guide is for anyone setting up the **Booki** Flutter app on a **MacBook**, to run it on the **iOS Simulator** or a **physical iPhone**.

> Setting up for Windows/Android instead? See [SETUP_WINDOWS_ANDROID.md](SETUP_WINDOWS_ANDROID.md).

---

## 1. What you'll need

Check these off as you go:

- [ ] A Mac running macOS 13 (Ventura) or newer
- [ ] **Xcode** (free, from the Mac App Store)
- [ ] **Homebrew** (a package manager for Mac)
- [ ] **Flutter SDK**
- [ ] **CocoaPods** (installed via Homebrew below)
- [ ] **Git**
- [ ] A code editor — [VS Code](https://code.visualstudio.com/) or Android Studio, either works
- [ ] A free **Supabase** account, invited to the project's Supabase organization
- [ ] An **OpenAI API key** → [platform.openai.com](https://platform.openai.com) (needed for the AI chat & venue search features)
- [ ] (Optional) An iPhone + USB cable, if you want to test on a real device instead of the Simulator
- [ ] (Optional) A free Apple ID, if you want to run the app on a real iPhone

---

## 2. Install Xcode

1. Open the **App Store** app on your Mac.
2. Search for **Xcode** and click **Get / Install**. This is a large download (10+ GB) and can take a while.
3. Once installed, open Xcode once so it can finish setting itself up, and accept the license agreement.
4. Open **Terminal** (press `Cmd + Space`, type "Terminal", hit Enter) and run:
   ```bash
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ```

---

## 3. Install Homebrew

If you don't already have Homebrew, open **Terminal** and run:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Follow any on-screen instructions it gives you at the end (it may ask you to add Homebrew to your PATH).

---

## 4. Install Flutter

```bash
brew install --cask flutter
```

Then verify everything is set up correctly:

```bash
flutter doctor
```

`flutter doctor` checks your machine and tells you what's missing. Fix anything it flags with a ❌ or ⚠️ before continuing — it usually tells you exactly what command to run.

> This project needs a fairly recent Flutter version (Dart SDK `3.10.8` or newer). Run `flutter --version` to check — if it's older, run `flutter upgrade`.

---

## 5. Install CocoaPods

CocoaPods manages the native iOS libraries the app depends on.

```bash
brew install cocoapods
```

---

## 6. Clone the project

```bash
git clone <your-repo-url> booki
cd booki
```

(Replace `<your-repo-url>` with the actual GitHub/GitLab URL for this project.)

---

## 7. Install the app's dependencies

From inside the `booki` folder:

```bash
flutter pub get
```

This downloads all the Dart/Flutter packages the app needs (and also generates the in-app translation files automatically).

---

## 8. Set up Supabase (the backend)

Booki uses [Supabase](https://supabase.com) for its database, authentication, and serverless "Edge Functions" (used for AI chat, venue embeddings, and account deletion). This project already has a shared Supabase project set up — you don't need to create your own.

### 8.1 Accept your invite & grab your credentials

1. You should have received an email invite to the project's Supabase organization — open it and accept it (create a free Supabase account first if you don't have one).
2. Once you can see the project in your [Supabase dashboard](https://supabase.com/dashboard), open it and go to **Project Settings → API**. You'll need two values from here in a moment:
   - **Project URL**
   - **`anon` `public` key**

> Don't have an invite yet? Ask whoever manages the Supabase project to invite your email address (**Project Settings → Team**) before continuing.

### 8.2 Install the Supabase CLI

```bash
brew install supabase/tap/supabase
```

### 8.3 Link the CLI to the project

From the `booki` project folder:

```bash
supabase login
supabase link --project-ref <project-ref>
```

`<project-ref>` is the short ID in the project's URL (e.g. `https://abcd1234.supabase.co` → the ref is `abcd1234`) — ask the project owner if you're not sure what it is.

> The database schema and Edge Functions are already deployed on the shared project, so there's nothing more to push for a normal setup. You'll only need `supabase db push` (to apply new migrations from `supabase/migrations/`) or `supabase functions deploy <name>` (to redeploy a function) if you're the one making changes to the database schema or the functions in `supabase/functions/`.

### 8.4 Function secrets (already configured)

The Edge Functions rely on secrets like `OPENAI_API_KEY` and `INTERNAL_EMBEDDING_SECRET`, which are already set on the shared project. You only need to touch these if you're setting up a **new** Supabase project of your own:

```bash
supabase secrets set OPENAI_API_KEY=your-openai-api-key-here
supabase secrets set INTERNAL_EMBEDDING_SECRET=make-up-any-long-random-string
```

---

## 9. Create your `.env` file

The app reads its Supabase connection details from a `.env` file in the project root (this file is intentionally **not** committed to Git, since it's per-developer/per-environment).

1. In the `booki` folder, create a new file named exactly `.env`.
2. Paste this in, replacing the placeholders with the **Project URL** and **`anon` key** from step 8.1:

   ```env
   SUPABASE_URL=your-project-url-here
   SUPABASE_ANON_KEY=your-anon-public-key-here
   ```

> ⚠️ **Security note:** This `.env` file gets bundled *inside* the app itself (see `pubspec.yaml`), so anything in it could be extracted from the installed app by a determined user. Only put the `SUPABASE_URL` and `SUPABASE_ANON_KEY` in it. **Never** put your `SUPABASE_SERVICE_ROLE_KEY` or `OPENAI_API_KEY` in this file — those belong only in the Supabase Edge Function secrets from step 8.4, which run on the server, not on the phone.

---

## 10. Run the app

### Option A — iOS Simulator (easiest, no iPhone needed)

1. Open the Simulator: in Terminal, run `open -a Simulator`, or open it from Xcode via **Xcode → Open Developer Tool → Simulator**.
2. Once the Simulator has booted, run from the `booki` folder:
   ```bash
   flutter run
   ```
3. If more than one device is available, Flutter will ask you to pick one — choose the simulator.

### Option B — A real iPhone

1. Plug your iPhone into your Mac with a USB (or USB-C) cable.
2. Unlock the phone. If prompted "Trust This Computer?", tap **Trust**.
3. Open the project in Xcode:
   ```bash
   open ios/Runner.xcworkspace
   ```
4. In Xcode, select the **Runner** project in the left sidebar → **Signing & Capabilities** tab → under **Team**, choose your Apple ID (add one via **Xcode → Settings → Accounts** if you haven't).
5. Close Xcode (or leave it open, it's not required after this) and run:
   ```bash
   flutter run
   ```
6. The first time, your iPhone may show an "Untrusted Developer" warning. On the phone, go to **Settings → General → VPN & Device Management**, tap your Apple ID/developer profile, and tap **Trust**.

If everything is set up correctly, the app will build and launch on your device or the Simulator.

---

## 11. Everyday commands

| What you want to do | Command |
|---|---|
| Run the app | `flutter run` |
| Run the app and see live errors clearly | `flutter run -v` |
| Reload code changes instantly while running | press `r` in the terminal running `flutter run` |
| Fully restart the app | press `R` (capital) in that same terminal |
| Check your environment is healthy | `flutter doctor` |
| Update Flutter itself | `flutter upgrade` |
| Re-download packages after pulling new code | `flutter pub get` |
| Clean build cache (if something's acting weird) | `flutter clean && flutter pub get` |

---

## 12. Troubleshooting

**"CocoaPods not installed" or pod-related build errors**
```bash
cd ios
pod install --repo-update
cd ..
flutter run
```

**`flutter doctor` shows an issue with Xcode license**
```bash
sudo xcodebuild -license accept
```

**App crashes immediately on launch / blank screen**
Almost always means the `.env` file is missing or has a typo. Double-check step 9 — make sure the file is named exactly `.env` (not `.env.txt`) and sits directly inside the `booki` folder.

**"No devices found"**
Make sure a Simulator is open (`open -a Simulator`) or your iPhone is plugged in, unlocked, and trusted. Run `flutter devices` to see what Flutter can see.

**Signing errors when running on a real iPhone**
Make sure you picked a **Team** under Signing & Capabilities in Xcode (step 10, Option B, point 4). A free Apple ID works fine for testing on your own device.

**Something is just broken and you don't know why**
```bash
flutter clean
flutter pub get
cd ios && pod install --repo-update && cd ..
flutter run
```

---

That's it — you should now have Booki running on macOS/iOS with a working Supabase backend. 🎉
