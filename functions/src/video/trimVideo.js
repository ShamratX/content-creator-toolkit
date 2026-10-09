const { secureCallable, HttpsError } = require("../lib/callable");
const { db, storage } = require("../lib/admin");
const { recordGeneratedContent } = require("../lib/generatedContent");
const { trimClip } = require("./audioMux");

const MIN_CLIP_SECONDS = 1;

/**
 * §5 Trim: cuts the caller's finished video to [startSeconds, endSeconds]
 * and saves it as a new library item. Editing your own output doesn't
 * consume a daily generation. Runs server-side with the bundled ffmpeg so
 * the app needs no native video-processing plugin.
 */
const trimVideo = secureCallable(
  async (request) => {
    const { jobId, startSeconds, endSeconds } = request.data || {};
    if (typeof jobId !== "string" || !jobId) {
      throw new HttpsError("invalid-argument", "jobId is required.");
    }
    if (
      typeof startSeconds !== "number" ||
      typeof endSeconds !== "number" ||
      !Number.isFinite(startSeconds) ||
      !Number.isFinite(endSeconds) ||
      startSeconds < 0 ||
      endSeconds - startSeconds < MIN_CLIP_SECONDS
    ) {
      throw new HttpsError("invalid-argument", `Pick a range of at least ${MIN_CLIP_SECONDS}s.`);
    }

    const snap = await db.collection("video_jobs").doc(jobId).get();
    const job = snap.exists ? snap.data() : null;
    if (!job || job.uid !== request.auth.uid) {
      throw new HttpsError("not-found", "Video not found.");
    }
    if (job.status !== "done" || !job.outputPath) {
      throw new HttpsError("failed-precondition", "This video isn't ready to trim yet.");
    }
    if (endSeconds > job.duration + 0.5) {
      throw new HttpsError("invalid-argument", "The range is longer than the video.");
    }

    const [source] = await storage.bucket().file(job.outputPath).download();
    const trimmed = await trimClip(source, startSeconds, Math.min(endSeconds, job.duration));

    const fileName = `users/${job.uid}/generated/video_trim_${Date.now()}.mp4`;
    const file = storage.bucket().file(fileName);
    await file.save(trimmed, { contentType: "video/mp4" });
    const [url] = await file.getSignedUrl({ action: "read", expires: Date.now() + 1000 * 60 * 60 * 24 * 365 });

    await recordGeneratedContent(job.uid, {
      tool: "video",
      inputPrompt: job.prompt,
      outputUrl: url,
      outputType: "video",
      isPremiumOutput: job.premium,
      fileSizeBytes: trimmed.length,
    });

    return { outputUrl: url };
  },
  { timeoutSeconds: 300, memory: "1GiB" }
);

module.exports = { trimVideo };
