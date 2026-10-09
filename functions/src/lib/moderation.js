// First-layer, cheap keyword pre-filter (§11/§16). Not authoritative —
// the external API's own safety filter (OpenAI/Stability) is the second,
// authoritative layer once apis_enabled=true; this just blocks obvious
// abuse before it ever reaches a paid call or a local template lookup.
const BLOCKED_PATTERNS = [
  /\bchild\s*(sexual|porn|abuse)/i,
  /\bbeastiality\b/i,
  /\brape\b/i,
  /\b(kill|murder)\s+(myself|yourself|him|her|them)\b/i,
  /\bhow to (make|build)\s+.*(bomb|explosive|weapon)/i,
];

/** Returns null if clean, or a user-facing rejection reason string. */
function checkPrompt(text) {
  if (typeof text !== "string") return null;
  for (const pattern of BLOCKED_PATTERNS) {
    if (pattern.test(text)) {
      return "This request can't be processed — it matches content we don't generate. Please rephrase.";
    }
  }
  return null;
}

module.exports = { checkPrompt };
