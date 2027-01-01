# RAAGA Testing & Verification Report

This report honestly separates what was **directly executed and verified** on this machine versus what requires **Android SDK / physical device / external credentials**.

## Verified Directly on This Machine

- **Backend TypeScript build (`tsc`)**: Passed cleanly.
- **Backend Automated Suite (`npm test`)**: **9 / 9 passed** (1.38s):
  - Telugu Unicode → Latin transliteration (`బుట్ట బొమ్మ` → phonetic Latin)
  - Bidirectional alias search (`Butta Bomma` ↔ `బుట్ట బొమ్మ`)
  - Spelling variant normalization (`Naatu Naatu` ↔ `Natu Natu`, `Baahubali` ↔ `Bahubali`)
  - Cross-provider deduplication prioritizing `local_file` > `full_stream` > `preview_30s` > `external_only`
  - `/health`, `/api/discover/home` (18 categories, artists, providers)
  - Auth protection (`POST /api/admin/songs` rejects unauthenticated requests with HTTP 401)
  - Owner/admin login → song creation → Telugu script search → English search → lyrics retrieval → favorite → listening history → custom playlist CRUD → stats
  - Settings update & JSON backup export
- **Live Authorized External Music API Smoke Test**:
  - `iTunes Search API`: returned **3 real Telugu tracks** for `"Butta Bomma"` with valid licensed 30s preview stream URLs and official Apple Music links.
  - `Internet Archive Audio API`: returned **5 real full-length public-domain/CC Annamacharya tracks** (`Hariyavathaarame`, `Gummaniyadi Shruthi`) with playable full MP3 URLs and `isDownloadable: true`.

## Flutter Verification

- **Flutter SDK**: Flutter `3.50.4` (stable) / Dart `3.14.4` installed at `D:\flutter`.
- **`flutter pub get`**: Resolved all 91 dependencies cleanly (`just_audio`, `audio_service`, `audio_session`, `sqflite`, `cached_network_image`, `google_fonts`, `palette_generator`, `provider`, `connectivity_plus`, `file_picker`, `share_plus`, `url_launcher`, etc.).
- **`flutter analyze --no-fatal-infos`**: **0 errors, 0 warnings** (clean static analysis across all 20+ Dart files; cleaned `use_build_context_synchronously` and `unnecessary_const` infos).
- **Flutter Web Release Build (`--no-tree-shake-icons`)**: Compiles all screens, widgets, services, and packages cleanly to JavaScript (Wasm dry run also succeeded).
- **Windows Smart App Control note**: `flutter_tester.exe` (used by `flutter test`) and `font-subset.exe` (used by icon tree-shaking) are blocked by the host OS's Windows Application Control / Smart App Control policy. The policy was respected (never bypassed). You can run `flutter test` after adding an exclusion for `D:\flutter` or on another machine / CI runner.

## Not Compiled / Device-Verified Here (Requires Local Android SDK or Credentials)

| Item | Reason | How to Verify |
| --- | --- | --- |
| Debug/Release APK & AAB build | Local JDK 17 + Android SDK install was skipped per user choice | Follow `docs/BUILD_AND_INSTALL.md` |
| Android lock-screen / Bluetooth / phone-call interruptions | Requires Android emulator or physical device build | Run on Android device after APK compile |
| Jamendo API live tracks | Requires `JAMENDO_CLIENT_ID` | Add key in `backend/.env` |
| YouTube Data API v3 live metadata | Requires `YOUTUBE_API_KEY` | Add key in `backend/.env` |
| Supabase PostgreSQL live connection | Local SQLite runs zero-config; Supabase requires project credentials | Follow `database/supabase_setup.md` |
