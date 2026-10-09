const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

function load(jobDoc) {
  return proxyquire("../src/video/getVideoJobStatus", {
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
          doc: () => ({
            get: sinon.stub().resolves({ exists: jobDoc != null, data: () => jobDoc }),
          }),
        }),
      },
    },
  });
}

async function expectRejection(promise, code) {
  try {
    await promise;
    throw new Error("expected rejection");
  } catch (err) {
    expect(err.code).to.equal(code);
  }
}

describe("getVideoJobStatus — §5 job polling", () => {
  it("rejects a missing jobId", async () => {
    const { getVideoJobStatus } = load(null);
    await expectRejection(getVideoJobStatus({ auth: { uid: "u1" }, data: {} }), "invalid-argument");
  });

  it("returns not-found for a job that doesn't exist", async () => {
    const { getVideoJobStatus } = load(null);
    await expectRejection(getVideoJobStatus({ auth: { uid: "u1" }, data: { jobId: "j1" } }), "not-found");
  });

  it("hides another user's job behind not-found", async () => {
    const { getVideoJobStatus } = load({ uid: "someone-else", status: "done", outputUrl: "https://x" });
    await expectRejection(getVideoJobStatus({ auth: { uid: "u1" }, data: { jobId: "j1" } }), "not-found");
  });

  it("returns only status/outputUrl/error for the owner's job", async () => {
    const { getVideoJobStatus } = load({ uid: "u1", status: "generating", prompt: "secret prompt", outputUrl: null });
    const result = await getVideoJobStatus({ auth: { uid: "u1" }, data: { jobId: "j1" } });
    expect(result).to.deep.equal({ status: "generating", outputUrl: null, error: undefined });
  });
});
