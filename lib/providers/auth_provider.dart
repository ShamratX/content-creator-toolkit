import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_model.dart';
import 'service_providers.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

/// Live users/{uid} doc for the signed-in user, or null if signed out.
final userModelProvider = StreamProvider<UserModel?>((ref) {
  final authState = ref.watch(authStateProvider);
  final user = authState.value;
  if (user == null) return const Stream.empty();
  return ref.watch(authServiceProvider).watchUserModel(user.uid);
});

final isPremiumProvider = Provider<bool>((ref) {
  return ref.watch(userModelProvider).value?.isPremium ?? false;
});
