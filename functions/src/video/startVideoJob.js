const { secureCallable, HttpsError } = require("../lib/callable");
const { reserveUsage, releaseUsage, isPremiumUser } = require("../lib/usage");
const { getRemoteConfig } = require("../lib/remoteConfig");
const { checkPrompt } = require("../lib/moderation");
const { db, FieldValue } = require("../lib/admin");

const VALID_DURATIONS = [10, 15, 30];
const VALID_STYLES = ["Cinematic", "Casual", "Animated", "Professional"];
const VALID_MUSIC = ["Upbeat", "Calm", "Dramatic", "None", "Upload my own"];

const startVideoJob = secureCallable(async (request) => {
  const { prompt, duration, style, musicChoice = "None", customMusicPath } = request.data || {};

  if (typeof prompt !== "string" || !prompt.trim() || prompt.length > 500) {
    throw new HttpsError("invalid-argument", "Prompt is required (max 500 characters).");
  }
  if (!VALID_DURATIONS.includes(duration)) {
    throw new HttpsError("invalid-argument", "duration must be 10, 15, or 30.");
  }
  if (!VALID_STYLES.includes(style)) {
    throw new HttpsError("invalid-argument", "Invalid style.");
  }

  if (!VALID_MUSIC.includes(musicChoice)) {
    throw new HttpsError("invalid-argument", "Invalid music choice.");
  }
  // "Upload my own" must point at the caller's own audio_uploads/ file
  // (written by the client under storage.rules), never another user's path.
  const ownMusicPrefix = `users/${request.auth.uid}/audio_uploads/`;
  if (musicChoice === "Upload my own") {
    if (
      typeof customMusicPath !== "string" ||
      !customMusicPath.startsWith(ownMusicPrefix) ||
      customMusicPath.includes("..") ||
      customMusicPath.length <= ownMusicPrefix.length
    ) {
      throw new HttpsError("invalid-argument", "Upload a music file first.");
    }
  }

  const rejection = checkPrompt(prompt);
  if (rejection) {
    throw new HttpsError("invalid-argument", rejection);
  }

  const uid = request.auth.uid;
  const config = await getRemoteConfig();

  if (!config.apis_enabled) {
    // §5 Phase 1: Tool 2 is "Coming Soon" until paid video APIs are active.
    // The client should already be showing the locked screen; this is the
    // server-side backstop so a modified client can't force a paid call.
    throw new HttpsError("unavailable", "Video generation isn't live yet — coming soon.");
  }

  const premium = await isPremiumUser(uid);
  const cappedDuration = premium ? duration : Math.min(duration, 15);
  const { date } = await reserveUsage(uid, "video");

  try {
    const jobRef = db.collection("video_jobs").doc();
    await jobRef.set({
      uid,
      prompt,
      duration: cappedDuration,
      style,
      musicChoice,
      customMusicPath: musicChoice === "Upload my own" ? customMusicPath : null,
      premium,
      usageDate: date,
      status: "queued",
      outputUrl: null,
      error: null,
      createdAt: FieldValue.serverTimestamp(),
    });
    return { jobId: jobRef.id };
  } catch (err) {
    await releaseUsage(uid, "video", date);
    throw err;
  }
});

module.exports = { startVideoJob };
