# 🤖 Booki — Setup Guide for Windows & Android

This guide is for anyone setting up the **Booki** Flutter app on a **Windows PC**, to run it on an **Android Emulator** or a **physical Android phone**.

> Setting up for macOS/iOS instead? See [SETUP_MAC_IOS.md](SETUP_MAC_IOS.md).

---

## 1. What you'll need

Check these off as you go:

- [ ] A Windows PC (Windows 10 or 11)
- [ ] **Android Studio** (free — this gives you the Android SDK, an emulator, and everything else Android-related)
- [ ] **Flutter SDK**
- [ ] **Git for Windows**
- [ ] A code editor — [VS Code](https://code.visualstudio.com/) or Android Studio itself, either works
- [ ] A free **Supabase** account, invited to the project's Supabase organization
- [ ] (Optional) An Android phone + USB cable, if you want to test on a real device instead of the emulator

---

## 2. Install Git for Windows

Download and install it from [git-scm.com/download/win](https://git-scm.com/download/win). Default options are fine — just click Next through the installer.

---

## 3. Install Android Studio

1. Download it from [developer.android.com/studio](https://developer.android.com/studio).
2. Run the installer and keep the default options — make sure **Android SDK**, **Android SDK Platform**, and **Android Virtual Device** are all checked.
3. Open Android Studio once it's installed, and let it finish its first-time setup wizard (it downloads the Android SDK).
4. In Android Studio, go to **More Actions → SDK Manager** (or **Settings → Languages & Frameworks → Android SDK**) and make sure at least one recent **Android SDK Platform** (e.g. Android 14) is installed, along with the **Android SDK Command-line Tools**.

---

## 4. Install Flutter

1. Download the Flutter SDK zip from [flutter.dev](https://docs.flutter.dev/get-started/install/windows).
2. Extract it somewhere permanent with **no spaces in the path**, for example:
   ```
   C:\src\flutter
   ```
   (Do **not** put it in `Program Files` — spaces in the path cause problems.)
3. Add Flutter to your PATH:
   - Press the Windows key, search for **"Edit the system environment variables"**, open it.
   - Click **Environment Variables**.
   - Under **User variables**, select `Path` → **Edit** → **New**, and add:
     ```
     C:\src\flutter\bin
     ```
   - Click OK on everything to save.
4. Open a **new** PowerShell window (must be new, so it picks up the PATH change) and run:
   ```powershell
   flutter doctor
   ```
   This checks your setup and tells you what's missing. Fix anything flagged with a ❌ or ⚠️ — it usually tells you the exact command to run.

> This project needs a fairly recent Flutter version (Dart SDK `3.10.8` or newer). Run `flutter --version` to check — if it's older, run `flutter upgrade`.

### Accept Android licenses

```powershell
flutter doctor --android-licenses
```
Press `y` and Enter to accept each one.

---

## 5. Set up an Android emulator (if you don't have a physical phone handy)

1. Open Android Studio → **More Actions → Virtual Device Manager**.
2. Click **Create Device**, pick any modern phone (e.g. Pixel 7), click Next.
3. Pick a system image (e.g. the latest one with "Play Store" support) and download it if needed.
4. Finish the wizard, then click the ▶️ play button next to your new virtual device to boot it up.

---

## 6. Clone the project

Open **PowerShell** or **Git Bash** and run:

```powershell
git clone <your-repo-url> booki
cd booki
```

(Replace `<your-repo-url>` with the actual GitHub/GitLab URL for this project.)

---

## 7. Install the app's dependencies

From inside the `booki` folder:

```powershell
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

The easiest way on Windows is via [Scoop](https://scoop.sh/):

```powershell
iwr -useb get.scoop.sh | iex
scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
scoop install supabase
```

(No Scoop? You can also download the CLI binary directly from the [Supabase CLI releases page](https://github.com/supabase/cli/releases).)

### 8.3 Link the CLI to the project

From the `booki` project folder:

```powershell
supabase login
supabase link --project-ref <project-ref>
```

`<project-ref>` is the short ID in the project's URL (e.g. `https://abcd1234.supabase.co` → the ref is `abcd1234`) — ask the project owner if you're not sure what it is.

> The database schema and Edge Functions are already deployed on the shared project, so there's nothing more to push for a normal setup. You'll only need `supabase db push` (to apply new migrations from `supabase/migrations/`) or `supabase functions deploy <name>` (to redeploy a function) if you're the one making changes to the database schema or the functions in `supabase/functions/`.

### 8.4 Function secrets (already configured)

The Edge Functions rely on secrets like `OPENAI_API_KEY` and `INTERNAL_EMBEDDING_SECRET`, which are already set on the shared project. You only need to touch these if you're setting up a **new** Supabase project of your own:

```powershell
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
   GOOGLE_WEB_CLIENT_ID=your-google-web-client-id
   ```

   `GOOGLE_WEB_CLIENT_ID` is needed for "Continue with Google". Ask the project owner for it, and see [GOOGLE_SIGN_IN.md](GOOGLE_SIGN_IN.md) for the rest of the Google setup, including registering your debug SHA-1 / iOS config.

> ⚠️ **Security note:** This `.env` file gets bundled *inside* the app itself (see `pubspec.yaml`), so anything in it could be extracted from the installed app by a determined user. Only put the `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `GOOGLE_WEB_CLIENT_ID` in it. **Never** put your `SUPABASE_SERVICE_ROLE_KEY` or `OPENAI_API_KEY` in this file — those belong only in the Supabase Edge Function secrets from step 8.4, which run on the server, not on the phone.

> 💡 Windows tip: File Explorer may refuse to let you name a file starting with a dot. Create it from the terminal instead: `New-Item .env` in PowerShell, then open it in your editor and paste the content in.

---

## 10. Run the app

### Option A — Android Emulator (easiest, no physical phone needed)

1. Make sure your virtual device from step 5 is booted up and showing the Android home screen.
2. From the `booki` folder, run:
   ```powershell
   flutter run
   ```
3. If more than one device is available, Flutter will ask you to pick one — choose the emulator.

### Option B — A real Android phone

1. On your phone, enable **Developer Options**: go to **Settings → About phone**, tap **Build number** 7 times.
2. Go to **Settings → System → Developer options** and turn on **USB debugging**.
3. Plug the phone into your PC with a USB cable. On the phone, tap **Allow** when asked to trust this computer.
4. From the `booki` folder, run:
   ```powershell
   flutter run
   ```

If everything is set up correctly, the app will build and launch on your device or the emulator. The first build can take a few minutes — later ones are much faster.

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
| Clean build cache (if something's acting weird) | `flutter clean; flutter pub get` |

---

## 12. Troubleshooting

**`flutter doctor` complains about Android licenses**
```powershell
flutter doctor --android-licenses
```
and accept all with `y`.

**App crashes immediately on launch / blank screen**
Almost always means the `.env` file is missing or has a typo. Double-check step 9 — make sure the file is named exactly `.env` (not `.env.txt`) and sits directly inside the `booki` folder. (Windows sometimes hides file extensions and silently appends `.txt` — check **View → Show → File name extensions** in File Explorer if unsure.)

**"No devices found"**
Make sure an emulator is booted (see step 5) or your Android phone is plugged in with USB debugging enabled. Run `flutter devices` to see what Flutter can see.

**Gradle build fails / takes forever the first time**
The first Android build downloads a lot of dependencies — this is normal and can take 5–10 minutes on the first run. If it actually fails, try:
```powershell
flutter clean
flutter pub get
flutter run
```

**"flutter" is not recognized as a command**
Your PATH wasn't picked up. Close **all** terminal windows, open a brand-new one, and try again. Double-check step 4.3 if it still doesn't work.

**Something is just broken and you don't know why**
```powershell
flutter clean
flutter pub get
flutter run
```

---

That's it — you should now have Booki running on Windows/Android with a working Supabase backend. 🎉
