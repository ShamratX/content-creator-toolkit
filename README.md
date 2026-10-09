# Content Creator Toolkit

A Flutter + Firebase mobile app bundling four AI content tools — Caption Generator,
Prompt-to-Video Generator, Image+Prompt-to-Image Generator, and Text-to-Speech —
behind one account and one $4.99/mo subscription.

Full product/architecture spec: [`SPEC.md`](./SPEC.md).
Secrets inventory: [`SECRETS.md`](./SECRETS.md).

## Status

Build in progress, following the order in `SPEC.md` §12. This section is updated
as each milestone lands.

- [x] Repo, secrets scaffolding, pre-commit secret scan
- [x] Firestore/Storage security rules
- [x] Cloud Functions: captions, TTS, image, video (job-based), subscription verification, RTDN webhook, account deletion
- [x] Flutter app scaffold
- [x] Auth flow (Splash/Login/Signup/Guest, guest → account upgrade)
- [x] Home shell + 4 tool screens
- [x] Usage tracking UI
- [x] Subscription/paywall UI (guests must create an account first)
- [x] Remaining screens (Profile/Settings/Library/Help)
- [x] Ads integration (AdMob banner + interstitial every 3rd generation; off while `premium_enabled=false` and for Premium users)
- [x] App Check wired in the app (Cloud Functions enforce it)
- [x] Remaining tool features: image from gallery or camera, Download on image/video/audio results, "Upload my own" video music, server-side video Trim
- [x] Test layers 1–4 passing locally (analyze, format, unit, widget, function tests)
- [x] Firebase wiring (`flutterfire configure`, project `creator-toolkit-22149`, Android)
- [x] Layer 4 under the emulator suite (passing in CI)
- [ ] Layer 5 integration test — runs in CI on an Android emulator; needs JDK 21+ and an Android emulator locally
- [ ] Layer 6 device smoke test — needs an Android emulator image
- [ ] Play Store deployment prep (§13) — needs your Play/AdMob accounts, keystore, listing assets

## Setup (what you need to provide — see SPEC.md §10)

1. A Firebase project (free tier is enough to start).
2. `cp .env.example .env` (local-only dev toggles; the file is bundled as an asset,
   so the build fails without it). `FORCE_APIS_DISABLED` only applies to debug builds.
3. Run `firebase login`, then from this repo root: `flutterfire configure`.
   It writes `lib/firebase_options.dart` and `android/app/google-services.json`;
   both are local-only (gitignored, see SECRETS.md). Without a Firebase project,
   `cp lib/firebase_options.example.dart lib/firebase_options.dart` instead (CI
   does this). The Firebase Gradle plugins only apply when `google-services.json`
   exists. `.firebaserc` points at `creator-toolkit-22149`; the emulator suite
   runs under the placeholder id `content-creator-toolkit-dev` via `--project`.
4. App Check: in Firebase Console → App Check, register the Android app with
   Play Integrity (and iOS with App Attest). Debug builds use the debug provider —
   add the debug token printed in logcat under "Manage debug tokens". Cloud
   Functions reject calls without a valid App Check token.
5. Google Play Developer account (only needed before Play Store submission / billing).
6. API keys for Phase 2 (OpenAI, Stability/Replicate, Google Play service account) —
   set via `firebase functions:secrets:set <NAME>`, never in a committed file.
7. AdMob: replace Google's sample app id in `AndroidManifest.xml` / `Info.plist`, and
   pass the real unit ids to release builds with
   `--dart-define=ADMOB_BANNER_ID=… --dart-define=ADMOB_INTERSTITIAL_ID=…`.
8. Release signing: create an upload keystore and `android/key.properties`
   (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`) — see SECRETS.md.
   Without it, release builds are signed with the debug key.

Local emulator tests need JDK 21+ (current firebase-tools requirement).

## Day-to-day commands

```
flutter pub get
flutter analyze
flutter test
firebase emulators:exec "flutter test integration_test"   # with an Android emulator running
flutter run -d <device_id>

cd functions && npm install && npm test
firebase emulators:exec "cd functions && npm test"
firebase deploy --only functions,firestore:rules,storage:rules
```

## Project structure

```
lib/            Flutter app source (screens, services, models, widgets, config)
functions/      Cloud Functions backend (Node.js, plain JavaScript)
firestore.rules, storage.rules, firebase.json   Firebase project config
SPEC.md         Full production build spec (authoritative)
SECRETS.md      Where every secret lives and how to rotate it
```
