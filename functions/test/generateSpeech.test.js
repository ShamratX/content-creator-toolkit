const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

function load(overrides = {}) {
  return proxyquire("../src/tts/generateSpeech", {
    "../lib/callable": {
      "@noCallThru": true,
      secureCallable: (handler) => handler,
      HttpsError: class HttpsError extends Error {
        constructor(code, message) {
          super(message);
          this.code = code;
        }
      },
    },
    "../lib/usage": {
      "@noCallThru": true,
      reserveUsage: sinon.stub().resolves({ date: "2026-01-01" }),
      releaseUsage: sinon.stub().resolves(),
      isPremiumUser: sinon.stub().resolves(false),
    },
    "../lib/moderation": { "@noCallThru": true, checkPrompt: sinon.stub().returns(null) },
    "./voices": { "@noCallThru": true, isVoiceAllowed: () => true },
    "../lib/admin": {
      "@noCallThru": true,
      storage: {
        bucket: () => ({
          file: () => ({
            save: sinon.stub().resolves(),
            getSignedUrl: sinon.stub().resolves(["https://example.com/audio.mp3"]),
          }),
        }),
      },
    },
    "@google-cloud/text-to-speech": {
      "@noCallThru": true,
      TextToSpeechClient: class {
        synthesizeSpeech() {
          return Promise.resolve([{ audioContent: Buffer.from("fake-audio") }]);
        }
      },
    },
    ...overrides,
  });
}

describe("generateSpeech — input validation (§7, §15 Layer 2)", () => {
  const baseRequest = () => ({
    auth: { uid: "test-uid" },
    data: { text: "hello world", languageCode: "en-US", voiceId: "en-US-Standard-C", speed: 1, pitch: "Normal" },
  });

  it("rejects empty text", async () => {
    const { generateSpeech } = load();
    const req = baseRequest();
    req.data.text = "";
    try {
      await generateSpeech(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("invalid-argument");
    }
  });

  it("rejects text over 5000 characters", async () => {
    const { generateSpeech } = load();
    const req = baseRequest();
    req.data.text = "a".repeat(5001);
    try {
      await generateSpeech(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("invalid-argument");
    }
  });

  it("rejects a disallowed voice for the free tier", async () => {
    const { generateSpeech } = load({ "./voices": { "@noCallThru": true, isVoiceAllowed: () => false } });
    const req = baseRequest();
    try {
      await generateSpeech(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("permission-denied");
    }
  });

  it("succeeds on a valid request and returns an audio outputUrl", async () => {
    const { generateSpeech } = load();
    const result = await generateSpeech(baseRequest());
    expect(result.outputType).to.equal("audio");
    expect(result.outputUrl).to.be.a("string");
  });
});
