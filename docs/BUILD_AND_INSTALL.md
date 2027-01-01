# Installation & Android APK Build Guide

## Prerequisites

- **Installed & verified on this machine**:
  - Node.js `v26.7.0`, npm `11.19.0`, Git, Python 3.11
  - Flutter `3.50.4` (stable) / Dart `3.14.4` at `D:\flutter`
- **Needed ONLY to compile Android APK / AAB locally** (skipped during setup per your choice):
  - **JDK 17** (e.g., Eclipse Temurin 17 via `winget install EclipseAdoptium.Temurin.17.JDK`)
  - **Android Studio** (or Android SDK command-line tools + `build-tools` + `platform-tools` + Android API 34/35)

## Running the Backend Locally

```powershell
cd "d:\swaram telugu\backend"
Copy-Item .env.example .env
# Edit OWNER_PASSWORD and TOKEN_SECRET in .env before non-local use
npm install
npm run dev
```

Default URL: `http://localhost:4000`
- For **Android Emulator**: app defaults to `http://10.0.2.2:4000`.
- For **physical Android device** on same Wi-Fi: pass `--dart-define=RAAGA_API_URL=http://<YOUR_PC_LAN_IP>:4000` or change it inside **Settings → Branding & Server**.

## Building Android Debug APK, Release APK & App Bundle

Once JDK 17 and Android SDK are installed and `ANDROID_HOME` / `JAVA_HOME` are configured:

```powershell
cd "d:\swaram telugu\app"
D:\flutter\bin\flutter.bat doctor
D:\flutter\bin\flutter.bat pub get

# 1. Debug APK
D:\flutter\bin\flutter.bat build apk --debug --dart-define=RAAGA_API_URL=http://<YOUR_SERVER_IP>:4000

# 2. Release APK
D:\flutter\bin\flutter.bat build apk --release --dart-define=RAAGA_API_URL=https://your-raaga-api.example.com

# 3. Google Play / Android App Bundle (.aab)
D:\flutter\bin\flutter.bat build appbundle --release --dart-define=RAAGA_API_URL=https://your-raaga-api.example.com
```

Outputs are generated at:
- `app/build/app/outputs/flutter-apk/app-debug.apk`
- `app/build/app/outputs/flutter-apk/app-release.apk`
- `app/build/app/outputs/bundle/release/app-release.aab`

> **Release Signing Note**: Before distributing a release APK/AAB, generate a keystore with `keytool` and configure `android/key.properties` per the official Flutter Android signing docs.

## Android Background Audio Checklist

Already configured in `app/android/app/src/main/AndroidManifest.xml`:
- `AudioServiceActivity` launch activity
- `AudioService` foreground service (`foregroundServiceType="mediaPlayback"`)
- `MediaButtonReceiver` for Bluetooth / headphone button events
- Permissions: `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `BLUETOOTH_CONNECT`, `READ_MEDIA_AUDIO`.
