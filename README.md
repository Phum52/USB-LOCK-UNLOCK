# FlashLock

Android app (Flutter) that encrypts files with AES-256-GCM (PBKDF2-SHA256) for your flash drive.
Glass dark UI, 4 color themes, Thai/English, PIN + fingerprint app lock.

## Build on GitHub
1. Create a new GitHub repo and push this folder to the `main` branch.
2. Open the **Actions** tab → **Build APK** (runs automatically on push).
3. Download the `FlashLock-APK` artifact → install `app-release.apk` on your phone.

The workflow runs `flutter create` to generate the `android/` folder, so it is not stored in the repo.

## Use
- `+` button → Lock a file: pick a file, set a password, then save the `.flk` file onto your flash drive.
- `+` button → Unlock a file: pick a `.flk` file and save the decrypted copy.
- The original file is NOT deleted automatically.
- Forgot the password = the file cannot be recovered.

## Vault & opening files
- Vault tab → choose the folder on your flash drive that holds `.flk` files (remembered). New locked files are saved there automatically.
- Tap a file → enter password (or master password) → it is decrypted to a temp file and opened with your phone's own gallery/video/PDF app.
- Temp files are deleted automatically when the app locks or restarts.
- Settings → "Block screenshots" hides the app in recents and blocks screen capture (on by default).
