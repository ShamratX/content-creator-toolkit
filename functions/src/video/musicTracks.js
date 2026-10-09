// Bundled royalty-free background tracks, stored under a public Storage
// path at deploy time (not generated). "None" and "Upload my own" (handled
// separately via the audio_uploads/ Storage path, §5) are not listed here.
const TRACKS = {
  Upbeat: "music_beds/upbeat.mp3",
  Calm: "music_beds/calm.mp3",
  Dramatic: "music_beds/dramatic.mp3",
};

function trackPathFor(musicChoice) {
  return TRACKS[musicChoice] || null;
}

module.exports = { trackPathFor, TRACKS };
