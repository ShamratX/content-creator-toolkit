import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_model.dart';

/// Wraps Firebase Auth + the users/{uid} Firestore doc (§8 auth flow).
class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore, GoogleSignIn? googleSignIn})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance,
      _googleSignIn = googleSignIn ?? GoogleSignIn();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> _ensureUserDoc(User user, {bool isGuest = false}) async {
    final ref = _firestore.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    final model = UserModel(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? (isGuest ? 'Guest' : ''),
      isGuest: isGuest,
      subscriptionStatus: SubscriptionStatus.free,
      subscriptionExpiresAt: null,
      createdAt: DateTime.now(),
    );
    await ref.set(model.toNewUserDoc());
  }

  Future<User> signInAsGuest() async {
    final credential = await _auth.signInAnonymously();
    final user = credential.user!;
    await _ensureUserDoc(user, isGuest: true);
    return user;
  }

  Future<User> signUpWithEmail(String email, String password, String displayName) async {
    final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    final user = credential.user!;
    await user.updateDisplayName(displayName);
    await _ensureUserDoc(user);
    return user;
  }

  Future<User> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
    return credential.user!;
  }

  Future<User> signInWithGoogle() async {
    final account = await _googleSignIn.signIn();
    if (account == null) {
      throw StateError('Google sign-in was cancelled.');
    }
    final authentication = await account.authentication;
    final credential = GoogleAuthProvider.credential(idToken: authentication.idToken);
    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user!;
    await _ensureUserDoc(user);
    return user;
  }

  /// §11: a guest's anonymous uid can be lost on reinstall — link it to a
  /// permanent email credential instead of creating a brand-new account,
  /// so existing usage/content for this uid carries over.
  Future<User> upgradeGuestWithEmail(String email, String password, String displayName) async {
    final user = _auth.currentUser;
    if (user == null || !user.isAnonymous) {
      throw StateError('upgradeGuestWithEmail called without an active guest session.');
    }
    final credential = EmailAuthProvider.credential(email: email, password: password);
    final linked = await user.linkWithCredential(credential);
    await linked.user!.updateDisplayName(displayName);
    await _firestore.collection('users').doc(user.uid).update({
      'email': email,
      'displayName': displayName,
      'isGuest': false,
    });
    return linked.user!;
  }

  Future<void> sendPasswordResetEmail(String email) => _auth.sendPasswordResetEmail(email: email);

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  Stream<UserModel?> watchUserModel(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return UserModel.fromFirestore(uid, snap.data()!);
    });
  }
}
