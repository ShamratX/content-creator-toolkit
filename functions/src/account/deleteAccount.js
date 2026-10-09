const { secureCallable } = require("../lib/callable");
const { db, storage, auth } = require("../lib/admin");

async function deleteCollectionDeep(collRef) {
  const snap = await collRef.listDocuments();
  for (const docRef of snap) {
    const subcolls = await docRef.listCollections();
    for (const sub of subcolls) {
      await deleteCollectionDeep(sub);
    }
    await docRef.delete();
  }
}

/** §11: deleting an account cascades Firestore docs and Storage files. */
const deleteAccount = secureCallable(async (request) => {
  const uid = request.auth.uid;

  await deleteCollectionDeep(db.collection("usage").doc(uid).collection("daily"));
  await deleteCollectionDeep(db.collection("generated_content").doc(uid).collection("items"));
  await db.collection("usage").doc(uid).delete().catch(() => {});
  await db.collection("generated_content").doc(uid).delete().catch(() => {});
  await db.collection("users").doc(uid).delete();

  const [files] = await storage.bucket().getFiles({ prefix: `users/${uid}/` });
  await Promise.all(files.map((file) => file.delete().catch(() => {})));

  await auth.deleteUser(uid);

  return { deleted: true };
});

module.exports = { deleteAccount };
