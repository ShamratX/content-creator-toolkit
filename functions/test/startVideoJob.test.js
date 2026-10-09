const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

function load(overrides = {}) {
  return proxyquire("../src/video/startVideoJob", {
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
    "../lib/admin": {
      "@noCallThru": true,
      db: { collection: () => ({ doc: () => ({ set: sinon.stub().resolves(), id: "job-1" }) }) },
      FieldValue: { serverTimestamp: () => "server-ts" },
    },
    ...overrides,
  });
}

describe("startVideoJob — §5/§12 Phase 1 'Coming Soon' backstop", () => {
  const baseRequest = () => ({
    auth: { uid: "u1" },
    data: { prompt: "a dog running on a beach", duration: 15, style: "Cinematic", musicChoice: "Upbeat" },
  });

  it("blocks with 'unavailable' when apis_enabled=false, even if the client is modified", async () => {
    const { startVideoJob } = load();
    try {
      await startVideoJob(baseRequest());
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("unavailable");
    }
  });

  it("rejects an invalid duration", async () => {
    const { startVideoJob } = load({
      "../lib/remoteConfig": { "@noCallThru": true, getRemoteConfig: sinon.stub().resolves({ apis_enabled: true }) },
    });
    const req = baseRequest();
    req.data.duration = 99;
    try {
      await startVideoJob(req);
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("invalid-argument");
    }
  });

  it("creates a queued job and returns a jobId once apis_enabled=true", async () => {
    const { startVideoJob } = load({
      "../lib/remoteConfig": { "@noCallThru": true, getRemoteConfig: sinon.stub().resolves({ apis_enabled: true }) },
    });
    const result = await startVideoJob(baseRequest());
    expect(result.jobId).to.equal("job-1");
  });

  describe("'Upload my own' music", () => {
    const enabled = () =>
      load({
        "../lib/remoteConfig": { "@noCallThru": true, getRemoteConfig: sinon.stub().resolves({ apis_enabled: true }) },
      });
    const withMusic = (customMusicPath) => {
      const req = baseRequest();
      req.data.musicChoice = "Upload my own";
      req.data.customMusicPath = customMusicPath;
      return req;
    };

    it("accepts a file in the caller's own audio_uploads/", async () => {
      const result = await enabled().startVideoJob(withMusic("users/u1/audio_uploads/song.mp3"));
      expect(result.jobId).to.equal("job-1");
    });

    for (const [label, path] of [
      ["missing", undefined],
      ["another user's file", "users/u2/audio_uploads/song.mp3"],
      ["a path traversal", "users/u1/audio_uploads/../generated/x.mp4"],
      ["the bare folder", "users/u1/audio_uploads/"],
    ]) {
      it(`rejects ${label}`, async () => {
        try {
          await enabled().startVideoJob(withMusic(path));
          throw new Error("expected rejection");
        } catch (err) {
          expect(err.code).to.equal("invalid-argument");
        }
      });
    }
  });
});
