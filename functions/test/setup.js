// Firestore/Storage-touching tests run under `firebase emulators:exec`,
// which sets FIRESTORE_EMULATOR_HOST / FIREBASE_STORAGE_EMULATOR_HOST so
// the plain firebase-admin SDK (required by ../src/lib/admin.js) talks to
// the local emulator instead of production — no extra test SDK needed.
process.env.GCLOUD_PROJECT = process.env.GCLOUD_PROJECT || "content-creator-toolkit-dev";
