import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/services/auth_service.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

class MockGoogleSignIn extends Mock implements GoogleSignIn {}

class MockUserCredential extends Mock implements UserCredential {}

class MockUser extends Mock implements User {}

// ignore: subtype_of_sealed_class
class MockCollectionReference extends Mock implements CollectionReference<Map<String, dynamic>> {}

// ignore: subtype_of_sealed_class
class MockDocumentReference extends Mock implements DocumentReference<Map<String, dynamic>> {}

// ignore: subtype_of_sealed_class
class MockDocumentSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

void main() {
  late MockFirebaseAuth auth;
  late MockFirebaseFirestore firestore;
  late MockGoogleSignIn googleSignIn;
  late MockCollectionReference usersCollection;
  late AuthService service;

  setUpAll(() {
    registerFallbackValue(AuthCredential(providerId: 'password', signInMethod: 'password'));
  });

  setUp(() {
    auth = MockFirebaseAuth();
    firestore = MockFirebaseFirestore();
    googleSignIn = MockGoogleSignIn();
    usersCollection = MockCollectionReference();
    when(() => firestore.collection('users')).thenReturn(usersCollection);
    service = AuthService(auth: auth, firestore: firestore, googleSignIn: googleSignIn);
  });

  group('signInAsGuest', () {
    test('signs in anonymously and creates a users/{uid} doc when none exists', () async {
      final credential = MockUserCredential();
      final user = MockUser();
      final docRef = MockDocumentReference();
      final snapshot = MockDocumentSnapshot();

      when(() => user.uid).thenReturn('guest-uid');
      when(() => user.email).thenReturn(null);
      when(() => user.displayName).thenReturn(null);
      when(() => credential.user).thenReturn(user);
      when(() => auth.signInAnonymously()).thenAnswer((_) async => credential);
      when(() => usersCollection.doc('guest-uid')).thenReturn(docRef);
      when(() => docRef.get()).thenAnswer((_) async => snapshot);
      when(() => snapshot.exists).thenReturn(false);
      when(() => docRef.set(any())).thenAnswer((_) async {});

      final result = await service.signInAsGuest();

      expect(result.uid, 'guest-uid');
      verify(() => docRef.set(any(that: containsPair('isGuest', true)))).called(1);
    });

    test('does not overwrite an existing users/{uid} doc', () async {
      final credential = MockUserCredential();
      final user = MockUser();
      final docRef = MockDocumentReference();
      final snapshot = MockDocumentSnapshot();

      when(() => user.uid).thenReturn('existing-uid');
      when(() => user.email).thenReturn(null);
      when(() => user.displayName).thenReturn(null);
      when(() => credential.user).thenReturn(user);
      when(() => auth.signInAnonymously()).thenAnswer((_) async => credential);
      when(() => usersCollection.doc('existing-uid')).thenReturn(docRef);
      when(() => docRef.get()).thenAnswer((_) async => snapshot);
      when(() => snapshot.exists).thenReturn(true);

      await service.signInAsGuest();

      verifyNever(() => docRef.set(any()));
    });
  });

  group('upgradeGuestWithEmail', () {
    test('throws if there is no current anonymous user', () {
      when(() => auth.currentUser).thenReturn(null);

      expect(() => service.upgradeGuestWithEmail('a@b.com', 'password1', 'Name'), throwsA(isA<StateError>()));
    });

    test('throws if the current user is not anonymous', () {
      final user = MockUser();
      when(() => user.isAnonymous).thenReturn(false);
      when(() => auth.currentUser).thenReturn(user);

      expect(() => service.upgradeGuestWithEmail('a@b.com', 'password1', 'Name'), throwsA(isA<StateError>()));
    });
  });

  test('watchUserModel maps a missing doc to null', () {
    final docRef = MockDocumentReference();
    final snapshot = MockDocumentSnapshot();
    when(() => usersCollection.doc('uid-1')).thenReturn(docRef);
    when(() => docRef.snapshots()).thenAnswer((_) => Stream.value(snapshot));
    when(() => snapshot.exists).thenReturn(false);

    expect(service.watchUserModel('uid-1'), emits(null));
  });
}
