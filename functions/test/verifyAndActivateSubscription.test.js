const { expect } = require("chai");
const sinon = require("sinon");
const proxyquire = require("proxyquire");

function load({ userData = { isGuest: false }, verifyResult = { valid: true, expiresAtMs: Date.now() + 1000 } } = {}) {
  const updateStub = sinon.stub().resolves();
  const module = proxyquire("../src/subscription/verifyAndActivateSubscription", {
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
            get: sinon.stub().resolves({ exists: true, data: () => userData }),
            update: updateStub,
          }),
        }),
      },
      Timestamp: { fromMillis: (ms) => ({ ms }) },
    },
    "./playDeveloperApi": {
      "@noCallThru": true,
      verifySubscriptionPurchase: sinon.stub().resolves(verifyResult),
      GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: { value: () => "{}" },
    },
  });
  return { ...module, updateStub };
}

describe("verifyAndActivateSubscription — §9/§16 server-side verification", () => {
  const baseRequest = () => ({ auth: { uid: "u1" }, data: { purchaseToken: "tok_123" } });

  it("rejects a guest account (purchase must be tied to a permanent account)", async () => {
    const { verifyAndActivateSubscription } = load({ userData: { isGuest: true } });
    try {
      await verifyAndActivateSubscription(baseRequest());
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("failed-precondition");
    }
  });

  it("rejects when the Play Developer API says the purchase isn't active", async () => {
    const { verifyAndActivateSubscription } = load({ verifyResult: { valid: false, expiresAtMs: null } });
    try {
      await verifyAndActivateSubscription(baseRequest());
      throw new Error("expected rejection");
    } catch (err) {
      expect(err.code).to.equal("failed-precondition");
    }
  });

  it("activates premium on a valid purchase for a non-guest account", async () => {
    const { verifyAndActivateSubscription, updateStub } = load();
    const result = await verifyAndActivateSubscription(baseRequest());
    expect(result.subscriptionStatus).to.equal("premium");
    expect(updateStub.calledOnce).to.equal(true);
  });
});
