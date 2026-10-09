const { db, FieldValue } = require("./admin");

/** Writes a generated_content/{uid}/items/{id} doc per the §3 schema. */
async function recordGeneratedContent(uid, { tool, inputPrompt, outputUrl, outputType, isPremiumOutput, fileSizeBytes }) {
  const ref = db.collection("generated_content").doc(uid).collection("items").doc();
  await ref.set({
    tool,
    inputPrompt: inputPrompt || "",
    outputUrl,
    outputType,
    isPremiumOutput: !!isPremiumOutput,
    createdAt: FieldValue.serverTimestamp(),
    fileSizeBytes: fileSizeBytes || 0,
  });
  return ref.id;
}

module.exports = { recordGeneratedContent };
