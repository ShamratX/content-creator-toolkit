const data = require("./templates.json");

/**
 * Zero-cost Phase 1 fallback (§4): fills the bundled templates for the
 * chosen style with the user's topic, attaches a platform-appropriate
 * hashtag set, and trims to the platform's character limit. Produces up
 * to 10 captions, matching the shape the OpenAI-backed path returns so
 * the client UI never has to know which backend served the request.
 */
function generateLocalCaptions({ topic, style, platform }) {
  const templates = data.styles[style] || data.styles.Casual;
  const pool = data.hashtagPools[platform] || data.hashtagPools.Instagram;
  const rules = data.platformRules[platform] || data.platformRules.Instagram;

  return templates.slice(0, 10).map((template) => {
    const text = template.replace(/\{topic\}/g, topic).slice(0, rules.maxChars);
    const hashtags = shuffle([...pool]).slice(0, rules.hashtagCount);
    return { text, hashtags };
  });
}

function shuffle(arr) {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

module.exports = { generateLocalCaptions };
