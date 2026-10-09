const { secureCallable, HttpsError } = require("../lib/callable");
const { db } = require("../lib/admin");

// Convenience polling endpoint; the client may instead subscribe directly
// to video_jobs/{jobId} via Firestore (allowed read-only by the security
// rule for the job's own uid), per §5.
const getVideoJobStatus = secureCallable(async (request) => {
  const { jobId } = request.data || {};
  if (typeof jobId !== "string" || !jobId) {
    throw new HttpsError("invalid-argument", "jobId is required.");
  }

  const snap = await db.collection("video_jobs").doc(jobId).get();
  if (!snap.exists || snap.data().uid !== request.auth.uid) {
    throw new HttpsError("not-found", "Job not found.");
  }

  const { status, outputUrl, error } = snap.data();
  return { status, outputUrl, error };
});

module.exports = { getVideoJobStatus };
