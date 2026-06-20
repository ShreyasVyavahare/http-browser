# HTTP Browser — Flutter APK

A Flutter browser app that:
- ✅ Browses **HTTP and HTTPS** sites
- ✅ Allows **camera access** on HTTP IP addresses
- ✅ Allows **microphone access** on HTTP sites
- ✅ Allows **location access** on HTTP sites
- ✅ Trusts **user-installed / self-signed certificates**
- ✅ Bypasses Android's cleartext traffic block
- ✅ History, bookmarks, copy URL, page info

---

## 🚀 Build Options (No Android Studio Needed)

### Option 1: Codemagic (Easiest — Free)

1. Go to **https://codemagic.io** and sign up free
2. Click **"Add application"** → **"Flutter App"**
3. Connect your GitHub/GitLab or upload a ZIP of this folder
4. Under **Build triggers** → disable automatic triggers
5. Under **Build** → set:
   - Flutter version: **3.16.x** (stable)
   - Build for: **Android**
   - Build format: **APK**
6. Click **"Start new build"**
7. Download the APK from the **Artifacts** tab (~10 mins)

> **Free tier:** 500 build minutes/month — enough for many builds.

---

### Option 2: GitHub Actions (Free, Automated)

1. Push this project to a **GitHub repo**
2. Create `.github/workflows/build.yml`:

```yaml
name: Build APK
on: [push]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.16.0'
          channel: 'stable'
      - run: flutter pub get
      - run: flutter build apk --release
      - uses: actions/upload-artifact@v3
        with:
          name: http-browser.apk
          path: build/app/outputs/flutter-apk/app-release.apk
```

3. Push → Go to **Actions** tab → Download APK from **Artifacts**

---

### Option 3: Install Flutter Locally (Most Control)

```bash
# 1. Install Flutter
git clone https://github.com/flutter/flutter.git -b stable
export PATH="$PATH:`pwd`/flutter/bin"

# 2. Install Android command-line tools only (no Android Studio)
# Download from: https://developer.android.com/studio#command-line-tools-only
# Set ANDROID_HOME and add platform-tools to PATH

# 3. Accept licenses
flutter doctor --android-licenses

# 4. Build
cd http_browser
flutter pub get
flutter build apk --release

# APK is at: build/app/outputs/flutter-apk/app-release.apk
```

---

## 📱 Install the APK on Android

1. Copy the APK to your phone (USB, email, Google Drive)
2. On your phone: **Settings → Security → Install Unknown Apps** → allow your file manager
3. Open the APK file and tap **Install**
4. On first launch: grant **Camera, Microphone, Location** permissions

---

## 🔧 How HTTP Camera Access Works

The key settings that make this work:

| Setting | File | What it does |
|---|---|---|
| `usesCleartextTraffic="true"` | AndroidManifest.xml | Allows HTTP traffic |
| `network_security_config.xml` | res/xml/ | Trusts all CAs, allows cleartext |
| `MIXED_CONTENT_ALWAYS_ALLOW` | browser_screen.dart | WebView allows HTTP media |
| `onPermissionRequest` → GRANT | browser_screen.dart | Auto-grants camera/mic |
| `safeBrowsingEnabled: false` | browser_screen.dart | Disables Google safe browsing blocks |

---

## ⚠️ Known Limitation

Even with all these settings, **Chrome's WebView engine may still block `getUserMedia()` on HTTP** for certain Android versions (Android 9+). This is a Chromium security policy.

**If camera still doesn't work on HTTP**, the workaround is:
- Use the site via **HTTPS** if possible
- Set up a **local HTTPS proxy** (e.g. nginx with self-signed cert → this app trusts user certs)
- Use a **VPN/tunnel** that wraps HTTP in HTTPS

---

## 📁 Project Structure

```
http_browser/
├── lib/
│   ├── main.dart              # App entry, permissions
│   ├── browser_screen.dart    # Main browser UI + WebView
│   ├── history_screen.dart    # Browsing history
│   └── bookmarks_screen.dart  # Saved bookmarks
├── android/
│   ├── app/
│   │   ├── src/main/
│   │   │   ├── AndroidManifest.xml   # All permissions + HTTP
│   │   │   └── res/
│   │   │       ├── xml/network_security_config.xml  # Allow HTTP
│   │   │       └── values/styles.xml
│   │   └── build.gradle
│   ├── build.gradle
│   ├── settings.gradle
│   └── gradle.properties
└── pubspec.yaml               # Flutter dependencies
```
