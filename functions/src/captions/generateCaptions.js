const { secureCallable, HttpsError } = require("../lib/callable");
const { reserveUsage, releaseUsage } = require("../lib/usage");
const { getRemoteConfig } = require("../lib/remoteConfig");
const { checkPrompt } = require("../lib/moderation");
const { generateLocalCaptions } = require("./localTemplateEngine");
const { generateOpenAiCaptions, OPENAI_API_KEY } = require("./openaiCaptionEngine");

const VALID_STYLES = ["Funny", "Professional", "Viral", "Casual", "Emotional"];
const VALID_PLATFORMS = ["Instagram", "TikTok", "LinkedIn", "Facebook", "X"];

const generateCaptions = secureCallable(
  async (request) => {
    const { topic, style, platform } = request.data || {};

    if (typeof topic !== "string" || !topic.trim() || topic.length > 200) {
      throw new HttpsError("invalid-argument", "Topic is required (max 200 characters).");
    }
    if (!VALID_STYLES.includes(style)) {
      throw new HttpsError("invalid-argument", "Invalid style.");
    }
    if (!VALID_PLATFORMS.includes(platform)) {
      throw new HttpsError("invalid-argument", "Invalid platform.");
    }

    const rejection = checkPrompt(topic);
    if (rejection) {
      throw new HttpsError("invalid-argument", rejection);
    }

    const uid = request.auth.uid;
    const { date } = await reserveUsage(uid, "caption");

    try {
      const config = await getRemoteConfig();
      const captions = config.apis_enabled
        ? await generateOpenAiCaptions({ topic, style, platform })
        : generateLocalCaptions({ topic, style, platform });

      return { captions, source: config.apis_enabled ? "openai" : "local_template" };
    } catch (err) {
      await releaseUsage(uid, "caption", date);
      throw err;
    }
  },
  { secrets: [OPENAI_API_KEY] }
);

module.exports = { generateCaptions };
