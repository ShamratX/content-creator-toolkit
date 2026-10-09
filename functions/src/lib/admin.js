const { initializeApp, getApps } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");
const { getRemoteConfig } = require("firebase-admin/remote-config");
const { getAuth } = require("firebase-admin/auth");

if (getApps().length === 0) {
  initializeApp();
}

const db = getFirestore();
const storage = getStorage();
const remoteConfig = getRemoteConfig();
const auth = getAuth();

module.exports = { db, storage, remoteConfig, auth, FieldValue, Timestamp };
