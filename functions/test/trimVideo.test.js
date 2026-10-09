const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

const doneJob = () => ({
  uid: "u1",
  status: "done",
  outputPath: "users/u1/generated/video_1.mp4",
  duration: 15,
  prompt: "a dog on a beach",
  premium: false,
});

function load(jobDoc) {
  const saved = sinon.stub().resolves();
  const trimClip = sinon.stub().resolves(Buffer.from("trimmed"));
  const recordGeneratedContent = sinon.stub().resolves("c1");
  const file = (name) => ({
    download: sinon.stub().resolves([Buffer.from(`source:${name}`)]),
    save: saved,
    getSignedUrl: sinon.stub().resolves(["https://signed/trimmed.mp4"]),
  });
  const mod = proxyquire("../src/video/trimVideo", {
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
    "../lib/admin": {
      "@noCallThru": true,
      db: {
        collection: () => ({
          doc: () => ({ get: sinon.stub().resolves({ exists: jobDoc != null, data: () => jobDoc }) }),
        }),
      },
      storage: { bucket: () => ({ file }) },
    },
    "../lib/generatedContent": { "@noCallThru": true, recordGeneratedContent },
    "./audioMux": { "@noCallThru": true, trimClip },
  });
  return { ...mod, trimClip, recordGeneratedContent, saved };
}

async function expectRejection(promise, code) {
  try {
    await promise;
    throw new Error("expected rejection");
  } catch (err) {
    expect(err.code).to.equal(code);
  }
}

const req = (data) => ({ auth: { uid: "u1" }, data });

describe("trimVideo — §5 server-side trim", () => {
  it("rejects a range shorter than 1s", async () => {
    const { trimVideo } = load(doneJob());
    await expectRejection(trimVideo(req({ jobId: "j1", startSeconds: 3, endSeconds: 3.5 })), "invalid-argument");
  });

  it("rejects a negative start", async () => {
    const { trimVideo } = load(doneJob());
    await expectRejection(trimVideo(req({ jobId: "j1", startSeconds: -1, endSeconds: 4 })), "invalid-argument");
  });

  it("hides another user's video behind not-found", async () => {
    const { trimVideo } = load({ ...doneJob(), uid: "someone-else" });
    await expectRejection(trimVideo(req({ jobId: "j1", startSeconds: 0, endSeconds: 5 })), "not-found");
  });

  it("refuses a job that hasn't finished", async () => {
    const { trimVideo } = load({ ...doneJob(), status: "generating", outputPath: null });
    await expectRejection(trimVideo(req({ jobId: "j1", startSeconds: 0, endSeconds: 5 })), "failed-precondition");
  });

  it("rejects a range past the end of the video", async () => {
    const { trimVideo } = load(doneJob());
    await expectRejection(trimVideo(req({ jobId: "j1", startSeconds: 0, endSeconds: 40 })), "invalid-argument");
  });

  it("trims the stored output, saves it, and records a library item", async () => {
    const { trimVideo, trimClip, recordGeneratedContent, saved } = load(doneJob());
    const result = await trimVideo(req({ jobId: "j1", startSeconds: 2, endSeconds: 9 }));

    expect(result).to.deep.equal({ outputUrl: "https://signed/trimmed.mp4" });
    expect(trimClip.firstCall.args[0].toString()).to.equal("source:users/u1/generated/video_1.mp4");
    expect(trimClip.firstCall.args.slice(1)).to.deep.equal([2, 9]);
    expect(saved.calledOnce).to.equal(true);
    expect(recordGeneratedContent.firstCall.args[1]).to.include({ tool: "video", outputType: "video" });
  });
});
