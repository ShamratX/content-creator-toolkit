/// Mirrors functions/src/tts/voices.js — kept in sync manually since the
/// list is small; the Cloud Function is still the authoritative check.
class TtsVoice {
  final String id;
  final String gender;
  final bool premium;

  const TtsVoice(this.id, this.gender, {this.premium = false});
}

const Map<String, List<TtsVoice>> ttsVoicesByLanguage = {
  'en-US': [
    TtsVoice('en-US-Standard-C', 'female'),
    TtsVoice('en-US-Standard-D', 'male'),
    TtsVoice('en-US-Standard-E', 'female'),
    TtsVoice('en-US-Standard-B', 'male'),
    TtsVoice('en-US-Neural2-C', 'female', premium: true),
    TtsVoice('en-US-Neural2-D', 'male', premium: true),
    TtsVoice('en-US-Wavenet-F', 'female', premium: true),
  ],
  'en-GB': [
    TtsVoice('en-GB-Standard-A', 'female'),
    TtsVoice('en-GB-Standard-B', 'male'),
    TtsVoice('en-GB-Neural2-A', 'female', premium: true),
  ],
  'es-ES': [
    TtsVoice('es-ES-Standard-A', 'female'),
    TtsVoice('es-ES-Standard-B', 'male'),
    TtsVoice('es-ES-Neural2-A', 'female', premium: true),
  ],
  'fr-FR': [
    TtsVoice('fr-FR-Standard-A', 'female'),
    TtsVoice('fr-FR-Standard-B', 'male'),
    TtsVoice('fr-FR-Neural2-A', 'female', premium: true),
  ],
  'hi-IN': [
    TtsVoice('hi-IN-Standard-A', 'female'),
    TtsVoice('hi-IN-Standard-B', 'male'),
    TtsVoice('hi-IN-Neural2-A', 'female', premium: true),
  ],
};

const languageLabels = {
  'en-US': 'English (US)',
  'en-GB': 'English (UK)',
  'es-ES': 'Spanish',
  'fr-FR': 'French',
  'hi-IN': 'Hindi',
};
