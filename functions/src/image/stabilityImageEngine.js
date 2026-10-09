const axios = require("axios");
const FormData = require("form-data");
const { defineSecret } = require("firebase-functions/params");

const STABILITY_API_KEY = defineSecret("STABILITY_API_KEY");

// NOTE (verify before flipping apis_enabled=true): these are Stability AI's
// v2beta REST endpoints as documented at spec-write time. Stability's API
// surface changes — re-check https://platform.stability.ai/docs/api-reference
// for current endpoint paths/params before activating this path in Phase 2.
const BASE_URL = "https://api.stability.ai/v2beta/stable-image";

async function removeBackground(imageBuffer) {
  const form = new FormData();
  form.append("image", imageBuffer, { filename: "input.png" });

  const response = await axios.post(`${BASE_URL}/edit/remove-background`, form, {
    headers: {
      ...form.getHeaders(),
      Authorization: `Bearer ${STABILITY_API_KEY.value()}`,
      Accept: "image/*",
    },
    responseType: "arraybuffer",
    timeout: 60000,
  });
  return Buffer.from(response.data);
}

/** strength: 0.3 (Light) / 0.6 (Medium) / 0.9 (Strong) — maps to Stability's inpaint strength param (§6). */
async function generateBackground({ imageBuffer, prompt, strength }) {
  const form = new FormData();
  form.append("image", imageBuffer, { filename: "input.png" });
  form.append("prompt", prompt);
  form.append("strength", String(strength));
  form.append("output_format", "png");

  const response = await axios.post(`${BASE_URL}/edit/inpaint`, form, {
    headers: {
      ...form.getHeaders(),
      Authorization: `Bearer ${STABILITY_API_KEY.value()}`,
      Accept: "image/*",
    },
    responseType: "arraybuffer",
    timeout: 60000,
  });
  return Buffer.from(response.data);
}

module.exports = { removeBackground, generateBackground, STABILITY_API_KEY };
