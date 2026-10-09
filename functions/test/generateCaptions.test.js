const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

describe("generateCaptions — apis_enabled=false must never call OpenAI (§15 Layer 4)", () => {
  let openaiStub;
  let generateCaptionsModule;

  beforeEach(() => {
    openaiStub = sinon.stub().resolves([{ text: "should not be called", hashtags: [] }]);

    generateCaptionsModule = proxyquire("../src/captions/generateCaptions", {
      "../lib/callable": {
        "@noCallThru": true,
        secureCallable: (handler) => handler, // call the raw handler directly in tests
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
      },
      "../lib/remoteConfig": {
        "@noCallThru": true,
        getRemoteConfig: sinon.stub().resolves({ apis_enabled: false }),
      },
      "./openaiCaptionEngine": {
        "@noCallThru": true,
        generateOpenAiCaptions: openaiStub,
        OPENAI_API_KEY: { value: () => "unused-in-test" },
      },
    });
  });

  it("uses the local template engine and never touches OpenAI", async () => {
    const request = {
      auth: { uid: "test-uid" },
      data: { topic: "coffee shop launch", style: "Funny", platform: "Instagram" },
    };

    const result = await generateCaptionsModule.generateCaptions(request);

    expect(openaiStub.called).to.equal(false);
    expect(result.source).to.equal("local_template");
    expect(result.captions).to.have.length.greaterThan(0);
  });
});
