const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

function load(overrides = {}) {
  return proxyquire("../src/image/generateImageFromPrompt", {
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
    "../lib/remoteConfig": { "@noCallThru": true, getRemoteConfig: sinon.stub().resolves({ apis_enabled: false }) },
    "../lib/moderation": { "@noCallThru": true, checkPrompt: sinon.stub().returns(null) },
    "../lib/watermark": { "@noCallThru": true, applyWatermark: sinon.stub().callsFake((buf) => Promise.resolve(buf)) },
    "../lib/generatedContent": { "@noCallThru": true, recordGeneratedContent: sinon.stub().resolves("content-id") },
    "./stabilityImageEngine": {
      "@noCallThru": true,
      removeBackground: sinon.stub().resolves(Buffer.from("cutout")),
      generateBackground: sinon.stub().resolves(Buffer.from("generated")),
      STABILITY_API_KEY: { value: () => "unused-in-test" },
    },
    "../lib/admin": {
      "@noCallThru": true,
      storage: {
        bucket: () => ({
          file: () => ({
            download: sinon.stub().resolves([Buffer.from("fake-image")]),
            save: sinon.stub().resolves(),
            getSignedUrl: sinon.stub().resolves(["https://example.com/image.png"]),
          }),
        }),
      },
    },
    ...overrides,
  });
}

describe("generateImageFromPrompt — §6/§15 validation and Phase 1 fallback", () => {
  const baseRequest = () => ({
    auth: { uid: "u1" },
    data: {
      uploadedImagePath: "users/u1/uploads/photo.png",
      prompt: "sunset beach background",
      strength: "Medium",
      alreadyProcessedLocally: true,
    },
  });

  it("rejects an uploadedImagePath that doesn't belong to the caller", async () => {
    const { generateImageFromPrompt } = load();
    const req = baseRequest();
    req.data.uploadedImagePath = "users/someone-else/uploads/photo.png";
    try {
      await generateImageFromPrompt(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("invalid-argument");
    }
  });

  it("rejects an invalid strength value", async () => {
    const { generateImageFromPrompt } = load();
    const req = baseRequest();
    req.data.strength = "Extreme";
    try {
      await generateImageFromPrompt(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("invalid-argument");
    }
  });

  it("requires alreadyProcessedLocally when apis_enabled=false (never calls a paid API)", async () => {
    const { generateImageFromPrompt } = load();
    const req = baseRequest();
    req.data.alreadyProcessedLocally = false;
    try {
      await generateImageFromPrompt(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("failed-precondition");
    }
  });

  it("succeeds in Phase 1 mode and returns an image outputUrl", async () => {
    const { generateImageFromPrompt } = load();
    const result = await generateImageFromPrompt(baseRequest());
    expect(result.outputType).to.equal("image");
    expect(result.outputUrl).to.be.a("string");
  });
});
