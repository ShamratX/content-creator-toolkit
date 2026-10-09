# Content Creator Toolkit — Production Build Spec
2026-10-07 · Shamrat

## 1. Product Overview
**Content Creator Toolkit** is a single Flutter mobile app (Android first, iOS later) bundling four AI-powered content tools behind one account and one subscription. Target users: social media content creators and small business owners (aligned with the Townloc client base) in US/UK/CA/AU who need fast, cheap content production.
**The 4 tools (final scope, confirmed):**- 
Caption Generator — text prompt → social captions- 
Prompt-to-Video Generator — text prompt → short AI video- 
Image+Prompt-to-Image Generator — uploaded photo + prompt → new image with AI-generated background- 
Text-to-Speech — text → spoken audio file
**Monetization:** One subscription tier, no per-tool pricing. Free tier = limited daily uses + ads + watermark. Premium = $4.99/month, unlimited, no ads, no watermark, HD output. Billing via Google Play Billing (in-app purchase), managed centrally — not per tool.
**Rollout approach:** Ship with all 4 tools free (no paid APIs active, local/free-tier processing only) to build an install base and reviews first. Once a user base exists, activate paid APIs and the Premium subscription gate. This spec is written so the app is production-ready for App 1 launch (free tier) with Premium wiring already built-in but switched off via a remote config flag until the user is ready to turn it on.

## 2. Tech Stack & Architecture
**Frontend:** Flutter 3.x (Dart), single codebase for Android + iOS.- 
State management: Riverpod (or GetX — pick one, Riverpod recommended for testability)- 
HTTP: `dio`- 
Local storage: `shared_preferences` (settings), `hive` or `sqflite` (offline cache of generated content metadata)
**Backend-as-a-Service:** Firebase- 
Firebase Auth (Email + Google Sign-In; Guest/anonymous auth allowed)- 
Cloud Firestore (user profiles, usage counters, generated-content metadata)- 
Firebase Storage (generated images/videos/audio files)- 
Firebase Remote Config (feature flags: `apis_enabled`, `premium_enabled`, per-tool daily free limits — this is how the free-launch-then-monetize rollout is controlled without an app update)- 
Firebase Cloud Functions (Node.js) — **all third-party API calls (OpenAI, image-gen, video-gen, TTS) are proxied through Cloud Functions, never called directly from the Flutter app.** This keeps API keys off the device and lets usage limits be enforced server-side (a client-side limit can be bypassed by reinstalling the app).
**External APIs (only called when Remote Config ****`apis_enabled = true`****):**- 
Captions: OpenAI Chat Completions API (gpt-4o-mini for cost)- 
Prompt-to-Video: Stability AI (Stable Video Diffusion) or Runway ML API- 
Image+Prompt-to-Image: Stability AI (Stable Diffusion inpainting/background-replace endpoint) or Replicate API- 
Text-to-Speech: Google Cloud Text-to-Speech API (or ElevenLabs if higher quality voices wanted — Google TTS is cheaper and has a free tier)
**Payments:** `in_app_purchase` Flutter package wired to Google Play Billing (one subscription product id, e.g. `toolkit_premium_monthly`).
**Architecture diagram below shows the request flow for any "generate" action — this exact flow is reused for all 4 tools, only the Cloud Function endpoint and the external API differ.**
[Diagram: request flow · app → Cloud Function → external API → back]

The Flutter app never holds an API key; it calls a Cloud Function, which checks Firestore for remaining daily uses and the Remote Config flag before calling the external API.

## 3. Data Models & Firestore Schema
```
users/{uid}
  email: string
  displayName: string
  isGuest: boolean
  subscriptionStatus: "free" | "premium"
  subscriptionExpiresAt: timestamp | null
  createdAt: timestamp

usage/{uid}/daily/{yyyy-mm-dd}
  captions_used: number
  videos_used: number
  images_used: number
  tts_used: number

generated_content/{uid}/items/{contentId}
  tool: "caption" | "video" | "image" | "tts"
  inputPrompt: string
  outputUrl: string          // Firebase Storage download URL
  outputType: "text" | "video" | "image" | "audio"
  isPremiumOutput: boolean   // true = no watermark/HD
  createdAt: timestamp
  fileSizeBytes: number

remote_config (Firebase Remote Config, not Firestore)
  apis_enabled: boolean           // master switch for all external APIs
  premium_enabled: boolean        // master switch for subscription gate
  free_limit_captions: number     // default 5
  free_limit_videos: number       // default 1
  free_limit_images: number       // default 3
  free_limit_tts: number          // default 5
```

**Enforcement rule:** every Cloud Function that generates content first reads `usage/{uid}/daily/{today}`, compares against the relevant `free_limit_*` from Remote Config (unless `subscriptionStatus == "premium"`), and only then calls the external API and increments the counter. This is the single source of truth for limits — the Flutter app only reads the counter to display it, it never enforces the limit itself.

## 4. Tool 1 — Caption Generator
**Screen:** `CaptionGeneratorScreen`
**Inputs:**- 
Text field: topic/keyword (required, max 200 chars)- 
Style chips (single-select): Funny, Professional, Viral, Casual, Emotional- 
Platform chips (single-select, affects length/hashtag count): Instagram, TikTok, LinkedIn, Facebook, X
**Action:** "Generate" button → calls Cloud Function `generateCaptions(prompt, style, platform)` → OpenAI Chat Completions → returns array of 8–10 caption strings + suggested hashtags per caption.
**Output UI:** scrollable list of caption cards, each with:- 
Caption text- 
Hashtags row- 
Icon buttons: Copy, Save to library, Share (native share sheet)- 
"Regenerate" button at bottom of list (re-calls the function, consumes 1 more use)
**Loading state:** skeleton list (3 placeholder cards) while waiting, typical 3–5s.
**Empty/error state:** if API fails, show retry button + friendly message, do not consume a usage credit on failure.
**Limits:** Free = 5 generations/day (1 generation = up to 10 captions returned together). Premium = unlimited. Enforced server-side per §3.
**Free-tier-only fallback (Phase 1, before ****`apis_enabled`****):** use a local template engine — a bundled JSON of caption templates per style/platform with `{topic}` placeholders — so this tool works with zero API cost on day one. When `apis_enabled` flips true, switch to the OpenAI-backed Cloud Function automatically (same UI, different backend call).

## 5. Tool 2 — Prompt-to-Video Generator
**Screen:** `PromptToVideoScreen`
**Inputs:**- 
Multiline text field: scene description prompt (required, max 500 chars)- 
Duration chips: 10s / 15s / 30s- 
Style chips: Cinematic, Casual, Animated, Professional- 
Music dropdown: Upbeat, Calm, Dramatic, None, "Upload my own" (file picker for audio)
**Action:** "Generate Video" → Cloud Function `generateVideo(prompt, duration, style, musicChoice)` → calls Stability AI / Runway video API → polls job status → on completion, muxes chosen music track with FFmpeg (server-side, in the Cloud Function or a follow-up Cloud Run job since video generation can exceed Cloud Function timeout) → uploads final MP4 to Firebase Storage → returns download URL.
**This is the heaviest tool — architecture note:** video generation routinely takes 30–90 seconds, longer than a standard Cloud Function timeout (default 60s, max 540s on 2nd gen). Use a 2nd-gen Cloud Function or Cloud Run with the job run asynchronously: the app calls `startVideoJob()`, gets a `jobId` back immediately, then polls `getVideoJobStatus(jobId)` every 3s (or subscribes to a Firestore doc at `video_jobs/{jobId}` that the function updates) and shows a progress bar driven by job status (`queued` → `generating` → `muxing_audio` → `done`/`failed`).
**Output UI:** video player (play/pause, scrub bar) once ready, with Download, Share, Regenerate, Trim (basic start/end trim using `video_editor` package) buttons.
**Limits:** Free = 1 video/day, watermark overlay burned into the output (small logo bottom-right), max 15s even if 30s selected. Premium = 5 videos/day, no watermark, full duration options, higher resolution.
**Phase 1 (apis_enabled = false) fallback:** this tool CANNOT run meaningfully with zero cost/API — true prompt-to-video needs a generative video API. Recommended Phase 1 behavior: show the tool as "Coming Soon" / locked with a "Notify me" button, OR ship a very limited free version using a cheaper image-generation call (1 still image from the prompt) animated with simple Ken-Burns zoom/pan + music via FFmpeg (no true AI video motion) — decide which before building; this spec defaults to the "Coming Soon until APIs activate" option since it is zero-cost and avoids shipping a misleading low-quality version.

## 6. Tool 3 — Image+Prompt-to-Image Generator
**Screen:** `ImagePromptGeneratorScreen`
**Inputs:**- 
Image picker (gallery / camera), required- 
Preview of uploaded image- 
Text field: prompt describing the desired result (e.g. "change background to a sunset beach", "add cinematic lighting"), required, max 300 chars- 
Background style chips (quick-select, auto-fills the prompt field): Beach, City, Forest, Indoor, Custom Color, Gradient, Blur- 
Strength slider: Light / Medium / Strong (maps to the inpainting `strength` parameter 0.3 / 0.6 / 0.9)
**Action:** "Generate" → Cloud Function `generateImageFromPrompt(imageFile, prompt, strength)` → uploads original image to Storage → calls Stability AI image-to-image / background-replace endpoint (or Replicate `background-removal` + `inpainting` chained: step 1 remove background with rembg-style API, step 2 generate new background from prompt, step 3 composite) → uploads result → returns URL.
**Output UI:** before/after slider or side-by-side comparison, with Undo (revert to original), Download, Share, Save, "Try different background" (re-run with same image, new prompt) buttons.
**Limits:** Free = 3 images/day, standard resolution (1024px), small watermark corner. Premium = unlimited, 4K upscale, no watermark.
**Phase 1 fallback:** background removal alone (no AI-generated replacement, just transparent PNG or solid color swap) can be done free/cheap with an on-device ML Kit Selfie Segmentation or a free-tier background-removal API (e.g. remove.bg has a limited free tier). Ship Phase 1 with: remove background (free, on-device via `google_mlkit_selfie_segmentation`) + replace with solid color or blur only (no AI-generated scene). Full prompt-based AI background generation activates with `apis_enabled = true`.

## 7. Tool 4 — Text-to-Speech
**Screen:** `TextToSpeechScreen`
**Inputs:**- 
Multiline text field (required, max 5000 chars, live character counter)- 
Language dropdown (45+ languages)- 
Voice dropdown (filtered by chosen language, 5–10 female + 5–10 male per language; "Preview" play icon next to each to hear a sample before generating)- 
Speed slider: 0.5x–2x- 
Pitch slider: Low/Normal/High (optional, hide for Phase 1 if the chosen TTS engine doesn't support pitch)
**Action:** "Generate Audio" → Cloud Function `generateSpeech(text, languageCode, voiceId, speed, pitch)` → Google Cloud Text-to-Speech API → returns MP3 Storage URL.
**Output UI:** audio player (play/pause, scrub bar, timeline), Download, Share, Regenerate (different voice), Save to library buttons.
**Limits:** Free = 5 generations/day, standard voices only, 128kbps. Premium = unlimited, premium/neural voices, 320kbps.
**Phase 1 fallback:** Google Cloud TTS has a genuinely free monthly tier (4 million characters/month for standard voices as of writing — verify current pricing before launch), so this tool CAN run with real API calls from day one at effectively zero cost for a small user base. Recommended: keep this tool fully live from launch (no local fallback needed), just cap it at the free-tier voice list until Premium unlocks neural voices.

## 8. Navigation, Screens & UI Flow
**Full screen list (build every one of these, no placeholders left unimplemented):**
| 
Screen | 
Route | 
Notes   
| 
SplashScreen | 
`/splash` | 
2s, checks auth state, routes to Home or Login   
| 
LoginScreen | 
`/login` | 
Email + Google Sign-In + "Continue as Guest"   
| 
SignupScreen | 
`/signup` | 
Email/password signup   
| 
HomeScreen | 
`/home` | 
Bottom nav shell wrapping the 4 tool tabs + Menu   
| 
CaptionGeneratorScreen | 
`/home/captions` | 
Tool 1, see §4   
| 
PromptToVideoScreen | 
`/home/video` | 
Tool 2, see §5   
| 
ImagePromptGeneratorScreen | 
`/home/image` | 
Tool 3, see §6   
| 
TextToSpeechScreen | 
`/home/tts` | 
Tool 4, see §7   
| 
ProfileScreen | 
`/menu/profile` | 
Avatar, name, email, member-since   
| 
SubscriptionScreen | 
`/menu/subscription` | 
Current plan, today's usage per tool, Upgrade button, cancel/manage link   
| 
SettingsScreen | 
`/menu/settings` | 
Notifications toggle, quality, theme, language, about   
| 
LibraryScreen | 
`/menu/library` | 
All past generations, filterable by tool, newest first, tap to re-open/download/delete   
| 
HelpScreen | 
`/menu/help` | 
FAQ list, contact support (mailto), rate app link   
| 
PaywallScreen | 
`/paywall` | 
Shown when a free-tier limit is hit mid-action; "Upgrade" CTA   

**Bottom navigation bar (persistent on HomeScreen):** 5 tabs — Captions, Video, Image, Audio, Menu.
The diagram below is the full first-run flow a new user goes through, to resolve any ambiguity about ordering:
[Diagram: first-run flow · splash to home, guest path included]

## 9. Subscription & Monetization
**Product:** one Google Play subscription product id: `toolkit_premium_monthly`, $4.99/month, auto-renewing, managed via `in_app_purchase` package + `purchase_stream` listener.
**Flow:**- 
User hits a free-tier limit → app shows `PaywallScreen` with the benefits list and an "Upgrade — $4.99/mo" button.- 
Tap triggers `InAppPurchase.instance.buyNonConsumable(purchaseParam)`.- 
On successful purchase callback, the app calls Cloud Function `verifyAndActivateSubscription(purchaseToken)`, which server-side verifies the purchase with the Google Play Developer API (never trust the client-reported purchase status alone) and sets `users/{uid}.subscriptionStatus = "premium"` + `subscriptionExpiresAt`.- 
Firestore listener on the client updates UI instantly once the field flips.- 
Renewal/cancellation: handle via Google Play's Real-time Developer Notifications (RTDN) webhook → Cloud Function updates Firestore accordingly (expired → revert to `"free"`).
**Free tier limits (default values, overridable via Remote Config without an app update):**- 
Captions: 5/day- 
Video: 1/day (or "Coming Soon" in Phase 1, see §5)- 
Image: 3/day- 
TTS: 5/day
**Ads (free tier only):** Google AdMob banner on tool screens + interstitial every 3rd generation. Suppressed entirely for `subscriptionStatus == "premium"`.
**Watermark:** images/videos generated on the free tier get a small bottom-right logo composited server-side before the file is returned — never strip it client-side only, since a modified APK could bypass that.

## 10. Accounts & Keys the User Must Provide
This is the complete list — nothing else will be needed mid-build:
| 
# | 
Item | 
Needed for | 
When   
| 
1 | 
Google account | 
Firebase project, Play Console | 
Day 1   
| 
2 | 
Firebase project (free, created in Firebase Console) | 
Auth, Firestore, Storage, Functions, Remote Config | 
Day 1   
| 
3 | 
Google Play Developer account ($25 one-time) | 
Publishing the app, Billing | 
Before Play Store submission   
| 
4 | 
OpenAI API key | 
Captions (once `apis_enabled=true`) | 
Phase 2   
| 
5 | 
Stability AI or Replicate API key | 
Video + Image tools (once `apis_enabled=true`) | 
Phase 2   
| 
6 | 
Google Cloud TTS enabled on the Firebase project's GCP project | 
Text-to-Speech | 
Day 1 (free tier covers early usage)   
| 
7 | 
AdMob account + ad unit ids | 
Free-tier ads | 
Day 1 or whenever ads are turned on   
| 
8 | 
App icon + screenshots + privacy policy URL | 
Play Store listing | 
Before submission   

No other third-party account is required for this spec as written.

## 11. Error Handling & Edge Cases- 
**No internet:** detect via `connectivity_plus`; show a persistent banner and disable Generate buttons rather than letting a call fail silently.- 
**API/Cloud Function failure:** show retry button with the error message simplified for a non-technical user ("Something went wrong, try again"); never consume a usage credit when a generation fails server-side.- 
**Daily limit reached mid-session:** Generate button becomes disabled with inline text "Daily limit reached — resets in Xh Ym" and a link to `PaywallScreen`.- 
**Large file upload (image/video Storage upload) interrupted:** resumable upload via `firebase_storage`'s built-in resumable `putFile`; show progress %, allow cancel.- 
**Subscription purchase fails or is pending:** show "Purchase pending" state, don't unlock premium until server verification confirms it (step 3 in §9).- 
**User deletes account:** Cloud Function cascades delete of `users/{uid}`, `usage/{uid}`, `generated_content/{uid}` docs and their Storage files.- 
**Guest user wants to upgrade:** force login/signup before allowing a purchase (a purchase must be tied to a permanent account, not an anonymous Firebase UID that could be lost on reinstall).- 
**Content moderation:** run user prompts through a basic profanity/NSFW keyword filter client-side before sending to any paid API, and rely on the external API's own safety filters (OpenAI/Stability both reject disallowed prompts) as the second layer — surface their rejection reason to the user rather than a generic error.

## 12. Build Order — Execute Without Further Clarification
This is the exact sequence to execute end-to-end from this spec alone:- 
**Project scaffold:** `flutter create content_creator_toolkit`, set up folder structure (screens/services/models/widgets/utils per §2), add all dependencies from §2.- 
**Firebase wiring:** connect Firebase project (Auth, Firestore, Storage, Remote Config), add `google-services.json`, initialize in `main.dart`, set Remote Config defaults with `apis_enabled=false`, `premium_enabled=false` so the app is safe to run with zero API cost from the first build.- 
**Auth flow:** SplashScreen → LoginScreen → SignupScreen → Guest mode, per the diagram in §8.- 
**Home shell:** bottom nav bar + 4 tab routes + Menu, per §8's screen table.- 
**Tool 1 (Caption Generator):** build UI per §4, wire to the local-template fallback first (zero cost), then add the Cloud-Function/OpenAI path behind the `apis_enabled` flag.- 
**Tool 4 (Text-to-Speech):** build UI per §7, wire directly to Google Cloud TTS (safe to go live immediately per §7's note on its free tier).- 
**Tool 3 (Image+Prompt-to-Image):** build UI per §6, ship Phase 1 with on-device background removal + solid color/blur only; wire the full AI-generated-background path behind `apis_enabled`.- 
**Tool 2 (Prompt-to-Video):** build UI per §5; ship Phase 1 as "Coming Soon" locked screen; build the full async job-polling Cloud Function path behind `apis_enabled` so it's ready to flip on later without further app changes.- 
**Usage tracking + limits:** implement the Firestore `usage/` counters and server-side enforcement per §3, wired into all 4 tools uniformly.- 
**Subscription system:** implement `in_app_purchase`, `PaywallScreen`, the verification Cloud Function, and the RTDN webhook, per §9 — build this now even though `premium_enabled=false` at launch, so flipping it on later needs no code changes, only a Remote Config update plus creating the subscription product in Play Console.- 
**Remaining screens:** Profile, Settings, Library, Help, per §8.- 
**Ads integration:** AdMob wired but suppressed when `premium_enabled=false` (no point showing ads before monetization is even on) or shown per §9 once it is.- 
**QA pass:** test every tool's free-tier flow end-to-end with zero paid APIs active, confirm nothing crashes or calls an external API while `apis_enabled=false`.- 
**Deploy:** proceed to §13.

## 13. Deployment — Google Play Store Checklist- 
Google Play Developer account created, $25 fee paid- 
App signing key generated (`keytool`), kept safe — losing it means losing the ability to update the app- 
`applicationId` set in `android/app/build.gradle`, matching the Firebase project's registered package name- 
Release build: `flutter build appbundle --release`- 
Store listing: title, short description, full description, feature graphic (1024x500), icon (512x512), at least 2 phone screenshots per tool (8 total recommended)- 
Privacy policy page published (required — can be a simple hosted page given the app handles user content and accounts) and its URL added to the Play Console listing- 
Content rating questionnaire completed- 
Data safety form completed (declare what data is collected: email, usage data, user-generated content)- 
In-app product `toolkit_premium_monthly` created in Play Console (can be created now, activated later when `premium_enabled=true`)- 
Internal testing track used first (upload, test on a real device via the testers link) before Production release- 
Submit for review — typical review time a few hours to a few days for a new developer account's first app
Post-launch: monitor Firebase Crashlytics (add `firebase_crashlytics` package before first release) and the Play Console's pre-launch report for crashes on real devices before promoting from internal testing to production.

## 14. CLI-Based Build Workflow
Everything below runs from the shell — no Android Studio or VS Code GUI needed for the build itself (an editor is still useful for the user to read code later, but is not part of the build loop).
```
# one-time environment
flutter doctor                         # verify SDK, Android toolchain
flutter create content_creator_toolkit
cd content_creator_toolkit

# Firebase CLI (one-time)
npm install -g firebase-tools
firebase login
flutterfire configure                  # generates firebase_options.dart, links the project

# day-to-day loop
flutter pub get                        # install deps after editing pubspec.yaml
flutter analyze                        # static analysis — must be zero issues before commit
flutter test                           # unit + widget tests
dart format .                          # formatting

# running on a device/emulator from CLI
flutter devices                        # list available targets
flutter run -d <device_id>             # debug run with hot reload

# Cloud Functions (inside /functions)
cd functions && npm install
firebase emulators:start               # local Firestore + Functions emulator for testing before deploy
firebase deploy --only functions

# release build
flutter build appbundle --release      # for Play Store
flutter build apk --release --split-per-abi   # for direct testing/sideloading
```

**Principle for this build:** Claude works entirely through the shell — creating files, running `flutter analyze`/`flutter test`/`firebase emulators:start` after every meaningful change — and only hands back finished, passing code. The user's role is to supply the account credentials from §10 and run `flutter run` locally (or approve a CI step) to see it live; no manual code editing should be required on the user's side.

## 15. Testing & QA (Claude Self-Tests Before Calling Anything Done)
No feature is marked complete until it passes its own layer below. Claude runs all of this itself via CLI (§14) during the build — it is not handed to the user to verify.
**Layer 1 — Static analysis:** `flutter analyze` must return zero issues after every file change. `dart format --set-exit-if-changed .` must pass (consistent formatting).
**Layer 2 — Unit tests:** every service class (`api_service`, `auth_service`, `subscription_service`, `database_service`) gets a corresponding `test/services/*_test.dart` with mocked dependencies (use `mocktail`). Minimum coverage: all success paths + all documented error paths from §11.
**Layer 3 — Widget tests:** each of the 4 tool screens and the paywall get a `test/screens/*_test.dart` verifying: initial render, loading state shows on Generate tap, error state shows on a mocked failure, output renders on a mocked success, usage-limit-reached state disables the button.
**Layer 4 — Cloud Function tests:** each function (`generateCaptions`, `startVideoJob`, `getVideoJobStatus`, `generateImageFromPrompt`, `generateSpeech`, `verifyAndActivateSubscription`) tested against the Firebase emulator suite (`firebase emulators:exec`) — verifying the usage-limit check in §3 actually blocks a call once the daily counter is exceeded, and that `apis_enabled=false` short-circuits to the local fallback instead of calling an external API (this is the one check that must never fail, since it's what keeps Phase 1 at zero API cost).
**Layer 5 — Integration test:** one `integration_test/app_test.dart` driving the full first-run flow from §8's diagram end to end against the Firebase emulator (splash → guest login → generate a caption → hit daily limit → see paywall), run via `flutter test integration_test`.
**Layer 6 — Manual device smoke test:** Claude runs `flutter build apk --debug` and confirms it installs and launches on at least one emulator image before considering a milestone (from §12) finished; screenshots of each of the 4 tool screens are captured and reviewed before moving to the next milestone.
**Exit criteria for "production ready":** all 6 layers passing, zero `flutter analyze` issues, zero TODO/FIXME comments left in shipped code, every Cloud Function has a deployed-and-tested state in the emulator before being deployed for real.

## 16. Security & Risk Management
| 
Risk | 
Mitigation   
| 
API keys exposed in the app binary | 
All third-party API calls (OpenAI, Stability, Google TTS) go through Cloud Functions only; keys live in Firebase Functions config/Secret Manager, never in Flutter code or `.env` shipped in the APK   
| 
Client-side usage-limit bypass (modified APK, rooted device) | 
Daily limits enforced server-side in Cloud Functions against Firestore counters (§3); the client only displays the count, never gates on it   
| 
Fake/forged subscription unlocking premium | 
Purchases verified server-side via the Google Play Developer API in `verifyAndActivateSubscription` (§9), never trusting the client's purchase object alone   
| 
Firestore read/write abuse (a user editing another user's data via the client SDK) | 
Firestore Security Rules restricting every `users/{uid}`, `usage/{uid}`, `generated_content/{uid}` path to `request.auth.uid == uid` only; all writes to `subscriptionStatus` blocked from client rules entirely — only Cloud Functions (via Admin SDK, which bypasses rules) may set it   
| 
Storage abuse (uploading huge/malicious files) | 
Storage Security Rules capping file size and type per path (e.g. max 20MB, image/video/audio MIME types only); Cloud Functions validate file type again server-side before processing   
| 
Prompt injection / NSFW content generation | 
Client-side keyword pre-filter + reliance on OpenAI/Stability's built-in content moderation as the authoritative check (§11)   
| 
Account takeover | 
Firebase Auth handles password hashing/sessions; enforce email verification before allowing a subscription purchase; rate-limit login attempts via Firebase App Check   
| 
Bot / scripted abuse of free-tier generations | 
Firebase App Check enabled on all Cloud Function calls (verifies calls come from the real app, not a script hitting the endpoint directly)   
| 
Billing fraud (refund abuse, chargebacks) | 
Handled by Google Play Billing itself; the RTDN webhook (§9) keeps `subscriptionStatus` in sync with the real billing state including refunds/cancellations   
| 
Data loss | 
Firestore automatic backups enabled; Storage files are user-generated and non-critical, but a 30-day lifecycle rule can auto-delete old free-tier generations to control storage cost   
| 
Dependency vulnerabilities | 
`flutter pub outdated` and `npm audit` (for Cloud Functions) run before each release; no dependency pinned to a version with a known CVE   

**Firestore Security Rules and Storage Security Rules files are written and deployed (****`firebase deploy --only firestore:rules,storage:rules`****) as part of the build in §12 — not an afterthought.**

## 17. Responsiveness & Device Coverage
**Supported range:**- 
Android: minSdkVersion 23 (Android 6.0+, covers ~98% of active devices), targetSdkVersion = latest stable at build time- 
Screen sizes: small phones (360dp width) through large phones/foldables (480dp+) and tablets (600dp+) — use `LayoutBuilder`/`MediaQuery` breakpoints, not fixed pixel layouts, in every screen- 
Orientation: portrait is primary and required to work perfectly; landscape should not crash or clip content but is not a primary design target for a content-creation tool used on the go- 
Text scaling: UI must not break when the device's system font-size/accessibility scaling is increased (test at 1.3x scale minimum)
**Implementation rules carried through every screen built in §4–§8:**- 
No hardcoded pixel widths for text containers — use `Expanded`/`Flexible`/percentage-based sizing- 
Images/video players sized by `AspectRatio`, never fixed height- 
Bottom nav bar and all tap targets ≥ 48x48dp (accessibility minimum)- 
Long content (caption lists, library items) in scrollable `ListView.builder`, never unbounded `Column`
**Verification step (folded into Layer 6 of §15):** before any milestone is marked done, Claude runs the affected screen on at least two emulator profiles — one small phone (e.g. Pixel 4a, 1080x2340) and one tablet (e.g. Nexus 9, 1536x2048) — and confirms no overflow errors (`RenderFlex overflowed` in logs is treated as a failing test, not a warning to ignore).
