# Android Release Build Guide

This document provides step-by-step instructions for creating a signed, standalone Android release APK for Broke Travelers connected to the backend REST API.

---

## 1. Create a Keystore Outside the Repository

Generate a private signing keystore using Java's `keytool` utility. Keep the keystore in a secure directory outside the git repository (e.g. your user home directory).

```bash
keytool -genkey -v \
  -keystore ~/broke-travelers-upload.jks \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

> [!CAUTION]
> Never store the keystore inside the git repository. Keystores contain cryptographic signing keys that cannot be revoked once compromised.

---

## 2. Configure `android/key.properties`

Create a file named `key.properties` inside the `android/` directory (`android/key.properties`). This file is listed in `.gitignore` and must never be committed.

Specify the following four properties (field names only):

```properties
storePassword=
keyPassword=
keyAlias=
storeFile=
```

- `storePassword`: The password you chose for the keystore.
- `keyPassword`: The password you chose for the private key alias.
- `keyAlias`: The key alias (e.g., `upload`).
- `storeFile`: The path to your keystore file (e.g., `C:/Users/<User>/broke-travelers-upload.jks` or `/Users/<user>/broke-travelers-upload.jks`).

> [!IMPORTANT]
> If `android/key.properties` is missing, release builds will fail immediately with an explicit error: `"android/key.properties is missing: see docs/release-build.md"`. Debug builds and tests are unaffected and continue to use the default debug signing key.

---

## 3. Register Release SHA-1 in Firebase & Update `google-services.json`

For Google Sign-In and Firebase Authentication to work in release builds, the release certificate's SHA-1 fingerprint must be registered in the Firebase Console:

1. Extract the SHA-1 fingerprint from your release keystore:
   ```bash
   keytool -list -v -keystore <path-to-keystore>/broke-travelers-upload.jks -alias upload
   ```
2. In the [Firebase Console](https://console.firebase.google.com):
   - Navigate to **Project Settings** -> **General** -> **Your apps** -> **Android app** (`com.nirvan.broketravelers`).
   - Click **Add fingerprint** and enter the release SHA-1.
   - Ensure both the **Debug SHA-1** (from `~/.android/debug.keystore`) and **Release SHA-1** are present.
3. Download the updated `google-services.json`.
4. Place it at `android/app/google-services.json` (this file is ignored by git and never committed).

---

## 4. Build the Release APK

Run the Flutter release build command with the production API base URL and Google OAuth Web Client ID:

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=https://broke-travelers-api.onrender.com \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
```

### Optional: Split per ABI

To generate smaller APKs tailored to specific device architectures (arm64-v8a, armeabi-v7a, x86_64):

```bash
flutter build apk --release --split-per-abi \
  --dart-define=API_BASE_URL=https://broke-travelers-api.onrender.com \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
```

---

## 5. Build Artifact Locations

After the build completes successfully:

- **Single universal APK**:
  `build/app/outputs/flutter-apk/app-release.apk`
- **Split per ABI APKs** (if `--split-per-abi` was used):
  - `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (modern 64-bit Android devices)
  - `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk` (older 32-bit Android devices)
  - `build/app/outputs/flutter-apk/app-x86_64-release.apk` (emulators / x86 devices)

---

## 6. Installation & Distribution

### Via ADB
Connect your Android device with USB debugging enabled:
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Manual Sharing
Share `app-release.apk` directly with testers via Google Drive, Telegram, or internal channels. Instruct testers to allow installing unknown apps from their file manager or browser.

---

## 7. Test-Before-Sharing Checklist

Before distributing a release build to testers, complete this manual verification flow on a test device:

1. [ ] **Email Sign-In**: Sign in with an existing email/password account.
2. [ ] **Google Sign-In**: Tap "Continue with Google" and complete sign-in (validates release SHA-1 in Firebase).
3. [ ] **Create Group**: Create a new savings group with name and due day.
4. [ ] **Join with Code**: Accept an invitation code to join an existing group.
5. [ ] **Submit Payment**: Submit a periodic payment with method and transaction reference.
6. [ ] **Process Termination & Cold Restart**: Force-kill the app process from Android Recents and relaunch; verify the session is restored and the dashboard loads without re-login.

---

## 8. Operational Notes

### Render Free-Tier Cold Starts
The backend API (`broke-travelers-api.onrender.com`) runs on Render's free tier. If the service has been idle, the container spins down. The first network request upon opening the app may take up to **50–60 seconds** while the container wakes up. Subsequent requests respond in normal latency (< 200 ms).

### Dual SHA-1 Registration
Google Sign-In will fail with code `10` (`DEVELOPER_ERROR`) if the APK's signing certificate SHA-1 is missing from the Firebase project. Maintain both debug and release SHA-1 fingerprints in the Firebase Console so developers can run both local debug builds and release APKs seamlessly.

### Versioning
Before building an APK to share with testers, bump the version code and name in `pubspec.yaml`:
```yaml
version: 1.0.0+2  # format: <version-name>+<version-code>
```
Android uses the integer `versionCode` (after the `+`) to determine if an installed APK can be upgraded without uninstalling. Increment `versionCode` by 1 for each test build shared.
