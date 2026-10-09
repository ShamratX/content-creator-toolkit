const sharp = require("sharp");
const { secureCallable, HttpsError } = require("../lib/callable");
const { reserveUsage, releaseUsage, isPremiumUser } = require("../lib/usage");
const { getRemoteConfig } = require("../lib/remoteConfig");
const { checkPrompt } = require("../lib/moderation");
const { applyWatermark } = require("../lib/watermark");
const { recordGeneratedContent } = require("../lib/generatedContent");
const { storage } = require("../lib/admin");
const { removeBackground, generateBackground, STABILITY_API_KEY } = require("./stabilityImageEngine");

const STRENGTH_MAP = { Light: 0.3, Medium: 0.6, Strong: 0.9 };

async function downloadToBuffer(storagePath) {
  const [buffer] = await storage.bucket().file(storagePath).download();
  return buffer;
}

async function uploadFinal(uid, buffer) {
  const fileName = `users/${uid}/generated/image_${Date.now()}.png`;
  const file = storage.bucket().file(fileName);
  await file.save(buffer, { contentType: "image/png" });
  const [url] = await file.getSignedUrl({ action: "read", expires: Date.now() + 1000 * 60 * 60 * 24 * 365 });
  return { url, fileName };
}

const generateImageFromPrompt = secureCallable(
  async (request) => {
    const { uploadedImagePath, prompt, strength, alreadyProcessedLocally } = request.data || {};

    if (typeof uploadedImagePath !== "string" || !uploadedImagePath.startsWith(`users/${request.auth.uid}/uploads/`)) {
      throw new HttpsError("invalid-argument", "uploadedImagePath must be the caller's own uploaded file.");
    }
    if (typeof prompt !== "string" || !prompt.trim() || prompt.length > 300) {
      throw new HttpsError("invalid-argument", "Prompt is required (max 300 characters).");
    }
    if (!STRENGTH_MAP[strength]) {
      throw new HttpsError("invalid-argument", "strength must be Light, Medium, or Strong.");
    }

    const rejection = checkPrompt(prompt);
    if (rejection) {
      throw new HttpsError("invalid-argument", rejection);
    }

    const uid = request.auth.uid;
    const premium = await isPremiumUser(uid);
    const { date } = await reserveUsage(uid, "image");

    try {
      const config = await getRemoteConfig();
      let finalBuffer;

      if (config.apis_enabled) {
        const original = await downloadToBuffer(uploadedImagePath);
        const cutout = await removeBackground(original);
        finalBuffer = await generateBackground({
          imageBuffer: cutout,
          prompt,
          strength: STRENGTH_MAP[strength],
        });
        if (!premium) {
          finalBuffer = await sharp(finalBuffer).resize({ width: 1024, withoutEnlargement: true }).toBuffer();
        }
      } else {
        // Phase 1: client already ran on-device background removal +
        // solid-color/blur replace (§6) and uploaded the composited
        // result; this function only finalizes (resize/watermark) and
        // records it — it never calls a paid API while apis_enabled=false.
        if (!alreadyProcessedLocally) {
          throw new HttpsError(
            "failed-precondition",
            "AI background generation isn't live yet — process locally and set alreadyProcessedLocally."
          );
        }
        finalBuffer = await downloadToBuffer(uploadedImagePath);
      }

      if (!premium) {
        finalBuffer = await applyWatermark(finalBuffer);
      }

      const { url, fileName } = await uploadFinal(uid, finalBuffer);
      await recordGeneratedContent(uid, {
        tool: "image",
        inputPrompt: prompt,
        outputUrl: url,
        outputType: "image",
        isPremiumOutput: premium,
        fileSizeBytes: finalBuffer.length,
      });

      return { outputUrl: url, outputType: "image", storagePath: fileName };
    } catch (err) {
      await releaseUsage(uid, "image", date);
      throw err;
    }
  },
  { secrets: [STABILITY_API_KEY], timeoutSeconds: 120, memory: "1GiB" }
);

module.exports = { generateImageFromPrompt };
