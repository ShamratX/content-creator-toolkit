const axios = require("axios");
const { defineSecret } = require("firebase-functions/params");

const OPENAI_API_KEY = defineSecret("OPENAI_API_KEY");

/**
 * Phase 2 path (apis_enabled=true): OpenAI Chat Completions, gpt-4o-mini
 * for cost (§2). Asks for strict JSON so the Cloud Function never has to
 * guess-parse free text.
 */
async function generateOpenAiCaptions({ topic, style, platform }) {
  const prompt = `Write 8 to 10 social media captions for the platform "${platform}" in a "${style}" tone, about: "${topic}".
Return ONLY valid JSON: an array of objects with "text" (the caption) and "hashtags" (an array of 2-6 relevant hashtag strings, each starting with #). No other text.`;

  const response = await axios.post(
    "https://api.openai.com/v1/chat/completions",
    {
      model: "gpt-4o-mini",
      messages: [{ role: "user", content: prompt }],
      temperature: 0.9,
      response_format: { type: "json_object" },
    },
    {
      headers: {
        Authorization: `Bearer ${OPENAI_API_KEY.value()}`,
        "Content-Type": "application/json",
      },
      timeout: 25000,
    }
  );

  const raw = response.data.choices[0].message.content;
  const parsed = JSON.parse(raw);
  const list = Array.isArray(parsed) ? parsed : parsed.captions || parsed.items || [];
  return list.map((item) => ({
    text: String(item.text || "").slice(0, 2200),
    hashtags: Array.isArray(item.hashtags) ? item.hashtags.slice(0, 6) : [],
  }));
}

module.exports = { generateOpenAiCaptions, OPENAI_API_KEY };
