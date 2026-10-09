const { secureCallable, HttpsError } = require("../lib/callable");
const { db, Timestamp } = require("../lib/admin");
const { verifySubscriptionPurchase, GOOGLE_PLAY_SERVICE_ACCOUNT_JSON } = require("./playDeveloperApi");

const verifyAndActivateSubscription = secureCallable(
  async (request) => {
    const { purchaseToken } = request.data || {};
    if (typeof purchaseToken !== "string" || !purchaseToken) {
      throw new HttpsError("invalid-argument", "purchaseToken is required.");
    }

    const uid = request.auth.uid;
    const userSnap = await db.collection("users").doc(uid).get();
    if (!userSnap.exists || userSnap.data().isGuest) {
      // §11: a guest's anonymous uid can be lost on reinstall, so a
      // purchase must be tied to a permanent (email/Google) account.
      throw new HttpsError("failed-precondition", "Sign in with an account (not Guest) before upgrading.");
    }

    const { valid, expiresAtMs } = await verifySubscriptionPurchase(purchaseToken);
    if (!valid) {
      throw new HttpsError("failed-precondition", "This purchase could not be verified as active.");
    }

    await db.collection("users").doc(uid).update({
      subscriptionStatus: "premium",
      subscriptionExpiresAt: Timestamp.fromMillis(expiresAtMs),
      purchaseToken,
    });

    return { subscriptionStatus: "premium", subscriptionExpiresAt: expiresAtMs };
  },
  { secrets: [GOOGLE_PLAY_SERVICE_ACCOUNT_JSON] }
);

module.exports = { verifyAndActivateSubscription };
