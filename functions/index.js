const { generateCaptions } = require("./src/captions/generateCaptions");
const { generateSpeech } = require("./src/tts/generateSpeech");
const { generateImageFromPrompt } = require("./src/image/generateImageFromPrompt");
const { startVideoJob } = require("./src/video/startVideoJob");
const { processVideoJob } = require("./src/video/processVideoJob");
const { getVideoJobStatus } = require("./src/video/getVideoJobStatus");
const { trimVideo } = require("./src/video/trimVideo");
const { verifyAndActivateSubscription } = require("./src/subscription/verifyAndActivateSubscription");
const { playRtdnWebhook } = require("./src/subscription/playRtdnWebhook");
const { deleteAccount } = require("./src/account/deleteAccount");

module.exports = {
  generateCaptions,
  generateSpeech,
  generateImageFromPrompt,
  startVideoJob,
  processVideoJob,
  getVideoJobStatus,
  trimVideo,
  verifyAndActivateSubscription,
  playRtdnWebhook,
  deleteAccount,
};
