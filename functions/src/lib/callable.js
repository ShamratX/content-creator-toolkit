const { onCall, HttpsError } = require("firebase-functions/v2/https");

/**
 * Wraps a handler as an App-Check-enforced callable (§16: Firebase App
 * Check on every Cloud Function call, to block bot/scripted abuse that
 * hits the endpoint directly instead of through the real app). Requires
 * authentication by default since every tool is per-user.
 */
function secureCallable(handler, options = {}) {
  return onCall(
    {
      // The local emulator suite can't mint App Check tokens; production
      // never sets FUNCTIONS_EMULATOR, so enforcement is always on there.
      enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true",
      region: "us-central1",
      ...options,
    },
    async (request) => {
      if (!request.auth) {
        throw new HttpsError("unauthenticated", "Sign in (or continue as guest) first.");
      }
      try {
        return await handler(request);
      } catch (err) {
        if (err.code === "resource-exhausted") {
          throw new HttpsError("resource-exhausted", err.message);
        }
        if (err instanceof HttpsError) throw err;
        console.error(err);
        throw new HttpsError("internal", "Something went wrong, try again.");
      }
    }
  );
}

module.exports = { secureCallable, HttpsError };
