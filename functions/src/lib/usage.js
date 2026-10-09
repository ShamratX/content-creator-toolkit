const { db, FieldValue } = require("./admin");
const { getRemoteConfig } = require("./remoteConfig");

const TOOL_FIELD = {
  caption: "captions_used",
  video: "videos_used",
  image: "images_used",
  tts: "tts_used",
};

const TOOL_LIMIT_KEY = {
  caption: "free_limit_captions",
  video: "free_limit_videos",
  image: "free_limit_images",
  tts: "free_limit_tts",
};

function todayKey() {
  return new Date().toISOString().slice(0, 10); // YYYY-MM-DD (UTC)
}

async function isPremiumUser(uid) {
  const snap = await db.collection("users").doc(uid).get();
  if (!snap.exists) return false;
  const data = snap.data();
  if (data.subscriptionStatus !== "premium") return false;
  if (!data.subscriptionExpiresAt) return false;
  return data.subscriptionExpiresAt.toMillis() > Date.now();
}

/**
 * The single source of truth for the §3/§16 daily-limit rule: reserves one
 * use of `tool` for `uid` for today, server-side, inside a Firestore
 * transaction (so two concurrent requests can't both slip past the limit).
 * Premium users always pass. Throws a `resource-exhausted` HttpsError-shaped
 * error when the free limit is already used up for today.
 *
 * Returns { date, used, limit, premium } — call releaseUsage with the same
 * `date` if the generation call that follows ends up failing, so a failed
 * generation never permanently consumes a credit (§11).
 */
async function reserveUsage(uid, tool) {
  const premium = await isPremiumUser(uid);
  const date = todayKey();
  const field = TOOL_FIELD[tool];
  const docRef = db.collection("usage").doc(uid).collection("daily").doc(date);

  if (premium) {
    await docRef.set({ [field]: FieldValue.increment(1) }, { merge: true });
    return { date, used: null, limit: null, premium: true };
  }

  const config = await getRemoteConfig();
  const limit = config[TOOL_LIMIT_KEY[tool]];

  const result = await db.runTransaction(async (tx) => {
    const snap = await tx.get(docRef);
    const used = (snap.exists && snap.data()[field]) || 0;
    if (used >= limit) {
      const err = new Error(`Daily limit reached for ${tool}`);
      err.code = "resource-exhausted";
      throw err;
    }
    tx.set(docRef, { [field]: used + 1 }, { merge: true });
    return { used: used + 1, limit };
  });

  return { date, used: result.used, limit: result.limit, premium: false };
}

/** Best-effort rollback of a reservation when the generation call fails. */
async function releaseUsage(uid, tool, date) {
  try {
    const field = TOOL_FIELD[tool];
    const docRef = db.collection("usage").doc(uid).collection("daily").doc(date);
    await docRef.set({ [field]: FieldValue.increment(-1) }, { merge: true });
  } catch (err) {
    console.error("releaseUsage failed (non-fatal):", err.message);
  }
}

module.exports = { reserveUsage, releaseUsage, isPremiumUser, todayKey, TOOL_FIELD };
