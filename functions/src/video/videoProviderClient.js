const axios = require("axios");
const FormData = require("form-data");
const { defineSecret } = require("firebase-functions/params");

const STABILITY_API_KEY = defineSecret("STABILITY_API_KEY");

// *** VERIFY BEFORE ENABLING apis_enabled FOR VIDEO (§5, §10) ***
// Stability AI's Stable Video Diffusion is IMAGE-to-video, not text-to-video
// — there is no single-call text-to-video endpoint from Stability. This
// client therefore chains text-to-image (to turn the user's prompt into a
// seed frame) then image-to-video on that frame. Runway ML's Gen-3 API (the
// spec's named alternative, §5/§10) does support prompt-driven video
// directly and would collapse this to one call if chosen instead. Either
// way, re-check the provider's current API reference before flipping
// apis_enabled on for this tool — endpoint paths and params change.
const IMAGE_URL = "https://api.stability.ai/v2beta/stable-image/generate/core";
const VIDEO_URL = "https://api.stability.ai/v2beta/image-to-video";

async function generateSeedImage(prompt, style) {
  const form = new FormData();
  form.append("prompt", `${prompt}, ${style.toLowerCase()} style`);
  form.append("output_format", "png");

  const response = await axios.post(IMAGE_URL, form, {
    headers: { ...form.getHeaders(), Authorization: `Bearer ${STABILITY_API_KEY.value()}`, Accept: "image/*" },
    responseType: "arraybuffer",
    timeout: 60000,
  });
  return Buffer.from(response.data);
}

async function submitVideoJob({ prompt, style }) {
  const seedImage = await generateSeedImage(prompt, style);

  const form = new FormData();
  form.append("image", seedImage, { filename: "seed.png" });
  form.append("seed", "0");
  form.append("cfg_scale", "1.8");
  form.append("motion_bucket_id", "127");

  const response = await axios.post(VIDEO_URL, form, {
    headers: { ...form.getHeaders(), Authorization: `Bearer ${STABILITY_API_KEY.value()}` },
  });
  return response.data.id; // provider-side generation id; duration is enforced client-side via trim (§5)
}

async function pollVideoJob(providerJobId) {
  const response = await axios.get(`${VIDEO_URL}/result/${providerJobId}`, {
    headers: { Authorization: `Bearer ${STABILITY_API_KEY.value()}`, Accept: "video/*" },
    responseType: "arraybuffer",
    validateStatus: (status) => status === 200 || status === 202,
  });
  if (response.status === 202) {
    return { done: false };
  }
  return { done: true, videoBuffer: Buffer.from(response.data) };
}

module.exports = { submitVideoJob, pollVideoJob, STABILITY_API_KEY };
