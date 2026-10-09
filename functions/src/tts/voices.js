// Curated subset of Google Cloud TTS voices, split into the free-tier
// Standard list and the Premium Neural/Wavenet list (§7, §9). Keeping this
// list server-side means it can grow without an app update.
const STANDARD_VOICES = {
  "en-US": [
    { id: "en-US-Standard-C", gender: "female" },
    { id: "en-US-Standard-D", gender: "male" },
    { id: "en-US-Standard-E", gender: "female" },
    { id: "en-US-Standard-B", gender: "male" },
  ],
  "en-GB": [
    { id: "en-GB-Standard-A", gender: "female" },
    { id: "en-GB-Standard-B", gender: "male" },
  ],
  "es-ES": [
    { id: "es-ES-Standard-A", gender: "female" },
    { id: "es-ES-Standard-B", gender: "male" },
  ],
  "fr-FR": [
    { id: "fr-FR-Standard-A", gender: "female" },
    { id: "fr-FR-Standard-B", gender: "male" },
  ],
  "hi-IN": [
    { id: "hi-IN-Standard-A", gender: "female" },
    { id: "hi-IN-Standard-B", gender: "male" },
  ],
};

const NEURAL_VOICES = {
  "en-US": [
    { id: "en-US-Neural2-C", gender: "female" },
    { id: "en-US-Neural2-D", gender: "male" },
    { id: "en-US-Wavenet-F", gender: "female" },
  ],
  "en-GB": [{ id: "en-GB-Neural2-A", gender: "female" }],
  "es-ES": [{ id: "es-ES-Neural2-A", gender: "female" }],
  "fr-FR": [{ id: "fr-FR-Neural2-A", gender: "female" }],
  "hi-IN": [{ id: "hi-IN-Neural2-A", gender: "female" }],
};

function listVoices(languageCode, premium) {
  const standard = STANDARD_VOICES[languageCode] || [];
  if (!premium) return standard;
  return [...standard, ...(NEURAL_VOICES[languageCode] || [])];
}

function isVoiceAllowed(languageCode, voiceId, premium) {
  return listVoices(languageCode, premium).some((v) => v.id === voiceId);
}

module.exports = { listVoices, isVoiceAllowed, STANDARD_VOICES, NEURAL_VOICES };
