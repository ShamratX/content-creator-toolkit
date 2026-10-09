const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { storage } = require("../lib/admin");
const { releaseUsage } = require("../lib/usage");
const { recordGeneratedContent } = require("../lib/generatedContent");
const { trackPathFor } = require("./musicTracks");
const { muxMusic, burnWatermark } = require("./audioMux");
const { submitVideoJob, pollVideoJob, STABILITY_API_KEY } = require("./videoProviderClient");

const POLL_INTERVAL_MS = 3000;
const MAX_POLLS = 60; // up to ~3min, within the 540s 2nd-gen ceiling (§5)

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Async job pipeline for Tool 2 (§5): queued -> generating -> muxing_audio
 * -> done/failed. Triggered by startVideoJob's Firestore write so the
 * callable itself can return immediately with just a jobId.
 */
const processVideoJob = onDocumentCreated(
  { document: "video_jobs/{jobId}", secrets: [STABILITY_API_KEY], timeoutSeconds: 540, memory: "2GiB" },
  async (event) => {
    const jobRef = event.data.ref;
    const job = event.data.data();
    const { uid, prompt, duration, style, musicChoice, usageDate } = job;

    try {
      await jobRef.update({ status: "generating" });
      const providerJobId = await submitVideoJob({ prompt, duration, style });

      let videoBuffer = null;
      for (let i = 0; i < MAX_POLLS; i++) {
        await sleep(POLL_INTERVAL_MS);
        const result = await pollVideoJob(providerJobId);
        if (result.done) {
          videoBuffer = result.videoBuffer;
          break;
        }
      }
      if (!videoBuffer) {
        throw new Error("Video generation timed out upstream.");
      }

      const trackPath = job.customMusicPath || trackPathFor(musicChoice);
      if (trackPath) {
        await jobRef.update({ status: "muxing_audio" });
        const [musicBuffer] = await storage.bucket().file(trackPath).download();
        videoBuffer = await muxMusic(videoBuffer, musicBuffer);
      }

      if (!job.premium) {
        videoBuffer = await burnWatermark(videoBuffer);
      }

      const fileName = `users/${uid}/generated/video_${Date.now()}.mp4`;
      const file = storage.bucket().file(fileName);
      await file.save(videoBuffer, { contentType: "video/mp4" });
      const [url] = await file.getSignedUrl({ action: "read", expires: Date.now() + 1000 * 60 * 60 * 24 * 365 });

      await recordGeneratedContent(uid, {
        tool: "video",
        inputPrompt: prompt,
        outputUrl: url,
        outputType: "video",
        isPremiumOutput: job.premium,
        fileSizeBytes: videoBuffer.length,
      });

      // outputPath lets trimVideo re-read the file without parsing the signed URL.
      await jobRef.update({ status: "done", outputUrl: url, outputPath: fileName });
    } catch (err) {
      console.error("processVideoJob failed:", err);
      await releaseUsage(uid, "video", usageDate);
      await jobRef.update({ status: "failed", error: "Something went wrong, try again." });
    }
  }
);

module.exports = { processVideoJob };
