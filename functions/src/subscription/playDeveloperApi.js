const { google } = require("googleapis");
const { defineSecret } = require("firebase-functions/params");

const GOOGLE_PLAY_SERVICE_ACCOUNT_JSON = defineSecret("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON");

const PACKAGE_NAME = "com.contentcreatortoolkit.content_creator_toolkit"; // must match android/app/build.gradle.kts applicationId (§13)
const SUBSCRIPTION_PRODUCT_ID = "toolkit_premium_monthly"; // §9

let cachedClient = null;

async function getAndroidPublisherClient() {
  if (cachedClient) return cachedClient;
  const credentials = JSON.parse(GOOGLE_PLAY_SERVICE_ACCOUNT_JSON.value());
  const auth = new google.auth.GoogleAuth({
    credentials,
    scopes: ["https://www.googleapis.com/auth/androidpublisher"],
  });
  cachedClient = google.androidpublisher({ version: "v3", auth });
  return cachedClient;
}

/**
 * Server-side purchase verification (§9, §16) — never trust the client's
 * reported purchase status alone. Returns { valid, expiresAtMs, autoRenewing }.
 */
async function verifySubscriptionPurchase(purchaseToken) {
  const publisher = await getAndroidPublisherClient();
  const response = await publisher.purchases.subscriptionsv2.get({
    packageName: PACKAGE_NAME,
    token: purchaseToken,
  });

  const data = response.data;
  const lineItem = (data.lineItems || []).find((item) => item.productId === SUBSCRIPTION_PRODUCT_ID);
  const activeStates = ["SUBSCRIPTION_STATE_ACTIVE", "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"];
  const valid = activeStates.includes(data.subscriptionState);
  const expiresAtMs = lineItem?.expiryTime ? new Date(lineItem.expiryTime).getTime() : null;

  return { valid, expiresAtMs, autoRenewing: !!lineItem?.autoRenewingPlan?.autoRenewEnabled };
}

module.exports = { verifySubscriptionPurchase, GOOGLE_PLAY_SERVICE_ACCOUNT_JSON, PACKAGE_NAME, SUBSCRIPTION_PRODUCT_ID };
