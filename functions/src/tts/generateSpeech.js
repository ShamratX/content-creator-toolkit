const textToSpeech = require("@google-cloud/text-to-speech");
const { secureCallable, HttpsError } = require("../lib/callable");
const { reserveUsage, releaseUsage, isPremiumUser } = require("../lib/usage");
const { checkPrompt } = require("../lib/moderation");
const { isVoiceAllowed } = require("./voices");
const { storage } = require("../lib/admin");

const ttsClient = new textToSpeech.TextToSpeechClient();

const generateSpeech = secureCallable(async (request) => {
  const { text, languageCode, voiceId, speed, pitch } = request.data || {};

  if (typeof text !== "string" || !text.trim() || text.length > 5000) {
    throw new HttpsError("invalid-argument", "Text is required (max 5000 characters).");
  }
  if (typeof languageCode !== "string" || typeof voiceId !== "string") {
    throw new HttpsError("invalid-argument", "languageCode and voiceId are required.");
  }
  const speakingRate = Math.min(2, Math.max(0.5, Number(speed) || 1));
  const pitchSemitones = { Low: -4, Normal: 0, High: 4 }[pitch] ?? 0;

  const rejection = checkPrompt(text);
  if (rejection) {
    throw new HttpsError("invalid-argument", rejection);
  }

  const uid = request.auth.uid;
  const premium = await isPremiumUser(uid);

  if (!isVoiceAllowed(languageCode, voiceId, premium)) {
    throw new HttpsError(
      "permission-denied",
      premium ? "Unknown voice." : "That voice needs Premium — pick a standard voice or upgrade."
    );
  }

  const { date } = await reserveUsage(uid, "tts");

  try {
    const [response] = await ttsClient.synthesizeSpeech({
      input: { text },
      voice: { languageCode, name: voiceId },
      audioConfig: {
        audioEncoding: "MP3",
        speakingRate,
        pitch: pitchSemitones,
        sampleRateHertz: premium ? 48000 : 24000, // ~320kbps vs 128kbps feel (§7)
      },
    });

    const fileName = `users/${uid}/generated/tts_${Date.now()}.mp3`;
    const file = storage.bucket().file(fileName);
    await file.save(response.audioContent, { contentType: "audio/mpeg" });
    const [url] = await file.getSignedUrl({ action: "read", expires: Date.now() + 1000 * 60 * 60 * 24 * 365 });

    return { outputUrl: url, outputType: "audio" };
  } catch (err) {
    await releaseUsage(uid, "tts", date);
    throw err;
  }
});

module.exports = { generateSpeech };
