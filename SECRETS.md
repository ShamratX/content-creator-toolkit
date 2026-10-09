# Secrets Inventory

Every secret this project needs, where it actually lives, and how to rotate it.
Nothing in this list is ever committed to git — see `.gitignore`.

| Secret | Where it lives | Set with | Rotate |
|---|---|---|---|
| `google-services.json` (Firebase Android config) | `android/app/google-services.json`, gitignored | Downloaded from Firebase Console → Project settings → your Android app | Regenerate from console if the project is ever recreated; old file stops working once replaced |
| `lib/firebase_options.dart` (FlutterFire config, incl. the Firebase API key) | Local only, gitignored; `lib/firebase_options.example.dart` is the committed placeholder CI copies | `flutterfire configure` | Re-run `flutterfire configure`; restrict the key in Google Cloud Console → Credentials if it ever leaks |
| `GoogleService-Info.plist` (Firebase iOS config) | `ios/Runner/GoogleService-Info.plist`, gitignored | Downloaded from Firebase Console → Project settings → your iOS app | Same as above |
| `OPENAI_API_KEY` | Firebase Functions Secret Manager | `firebase functions:secrets:set OPENAI_API_KEY` | Revoke old key on platform.openai.com, set new value with the same command, redeploy functions |
| `STABILITY_API_KEY` (or `REPLICATE_API_TOKEN`) | Firebase Functions Secret Manager | `firebase functions:secrets:set STABILITY_API_KEY` | Revoke old key on the provider's dashboard, set new value, redeploy |
| Google Cloud TTS | Uses the Firebase project's own GCP service account — no separate key needed as long as the Text-to-Speech API is enabled on the linked GCP project | Enable via `gcloud services enable texttospeech.googleapis.com` or GCP Console | N/A (tied to project service account) |
| Google Play Developer API service account JSON (for server-side purchase verification) | Firebase Functions Secret Manager, stored as a single JSON string secret | `firebase functions:secrets:set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` (paste the full JSON key downloaded from Play Console → API access) | Revoke the service account key in Play Console, create a new one, re-set the secret |
| AdMob App ID + ad unit IDs | `android/app/src/main/AndroidManifest.xml` (App ID — not secret, but keep it project-specific) and `lib/config/ads_config.dart` (unit IDs, passed to release builds via `--dart-define=ADMOB_BANNER_ID=… --dart-define=ADMOB_INTERSTITIAL_ID=…` — not secret, AdMob unit IDs are safe to ship client-side) | Copied from AdMob console | Create new ad units in AdMob console if abused, swap the IDs |
| `android/key.properties` + the `.jks` upload keystore | Local machine only, gitignored, never regenerate once created (losing it means losing the ability to update the app on Play Store) | `keytool -genkey -v -keystore <name>.jks ...` | Cannot be rotated — back it up outside this repo (e.g. a password manager's file storage) the moment it's created |
| GitHub Actions secrets (`FIREBASE_TOKEN`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`) | GitHub repo → Settings → Secrets and variables → Actions | Set manually in the GitHub UI; `FIREBASE_TOKEN` via `firebase login:ci` | Regenerate via `firebase login:ci` for the token; re-base64 the keystore if it changes (it shouldn't) |

## Rules this project follows
- No secret is ever placed in `.env`, `functions/.env`, or any file tracked by git — those hold placeholders only (`.env.example`, `functions/.env.example`).
- A pre-commit hook (`.githooks/pre-commit`) scans staged diffs for common key patterns (`sk-...`, `AIza...`) and blocks the commit if one matches.
- Production API keys are read in Cloud Functions code via `process.env.<NAME>` after being defined with `firebase functions:secrets:set` — never hardcoded, never logged.
