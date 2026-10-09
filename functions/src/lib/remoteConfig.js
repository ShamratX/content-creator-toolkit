const { remoteConfig } = require("./admin");

const DEFAULTS = {
  apis_enabled: false,
  premium_enabled: false,
  free_limit_captions: 5,
  free_limit_videos: 1,
  free_limit_images: 3,
  free_limit_tts: 5,
};

const CACHE_TTL_MS = 60 * 1000;
let cache = null;
let cachedAt = 0;

/**
 * Reads the published Remote Config server template, cached for
 * CACHE_TTL_MS so every Cloud Function invocation doesn't refetch it.
 * Falls back to DEFAULTS (apis_enabled=false) if the template can't be
 * read, so a Remote Config outage never accidentally turns paid APIs on.
 */
async function getRemoteConfig() {
  // The emulator suite has no Remote Config; skip the doomed network call
  // (no credentials) so local runs and CI get the Phase 1 defaults at once.
  if (process.env.FUNCTIONS_EMULATOR === "true") {
    return DEFAULTS;
  }

  const now = Date.now();
  if (cache && now - cachedAt < CACHE_TTL_MS) {
    return cache;
  }

  try {
    const template = await remoteConfig.getServerTemplate();
    const config = template.evaluate();
    cache = {
      apis_enabled: config.getBoolean("apis_enabled"),
      premium_enabled: config.getBoolean("premium_enabled"),
      free_limit_captions: config.getNumber("free_limit_captions") || DEFAULTS.free_limit_captions,
      free_limit_videos: config.getNumber("free_limit_videos") || DEFAULTS.free_limit_videos,
      free_limit_images: config.getNumber("free_limit_images") || DEFAULTS.free_limit_images,
      free_limit_tts: config.getNumber("free_limit_tts") || DEFAULTS.free_limit_tts,
    };
    cachedAt = now;
    return cache;
  } catch (err) {
    console.warn("remoteConfig: falling back to safe defaults", err.message);
    return DEFAULTS;
  }
}

module.exports = { getRemoteConfig, DEFAULTS };
