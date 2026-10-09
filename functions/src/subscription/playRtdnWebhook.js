const { onRequest } = require("firebase-functions/v2/https");
const { db, Timestamp } = require("../lib/admin");
const { verifySubscriptionPurchase, GOOGLE_PLAY_SERVICE_ACCOUNT_JSON } = require("./playDeveloperApi");

// Real-time Developer Notifications (RTDN, §9) arrive as a Pub/Sub push
// subscription HTTP request. Configure the Pub/Sub push subscription with
// OIDC auth pointing at this function's URL once deployed, and restrict
// this endpoint's invoker to that service account in Cloud Run settings —
// this handler trusts the payload shape but re-verifies the purchase
// itself against the Play Developer API before changing any Firestore
// state, so a forged request body alone can't grant premium.
const playRtdnWebhook = onRequest(
  { secrets: [GOOGLE_PLAY_SERVICE_ACCOUNT_JSON], region: "us-central1" },
  async (req, res) => {
    try {
      const message = req.body?.message;
      if (!message?.data) {
        res.status(400).send("Missing Pub/Sub message data.");
        return;
      }

      const decoded = JSON.parse(Buffer.from(message.data, "base64").toString("utf8"));
      const purchaseToken = decoded.subscriptionNotification?.purchaseToken;
      if (!purchaseToken) {
        // Other RTDN types (e.g. test notifications) have no token; ack and exit.
        res.status(200).send("ok");
        return;
      }

      const usersSnap = await db.collection("users").where("purchaseToken", "==", purchaseToken).limit(1).get();
      if (usersSnap.empty) {
        console.warn("playRtdnWebhook: no user found for purchaseToken");
        res.status(200).send("ok");
        return;
      }

      const userRef = usersSnap.docs[0].ref;
      const { valid, expiresAtMs } = await verifySubscriptionPurchase(purchaseToken);

      if (valid) {
        await userRef.update({
          subscriptionStatus: "premium",
          subscriptionExpiresAt: Timestamp.fromMillis(expiresAtMs),
        });
      } else {
        await userRef.update({ subscriptionStatus: "free", subscriptionExpiresAt: null });
      }

      res.status(200).send("ok");
    } catch (err) {
      console.error("playRtdnWebhook error:", err);
      // 500 tells Pub/Sub to retry delivery.
      res.status(500).send("error");
    }
  }
);

module.exports = { playRtdnWebhook };
