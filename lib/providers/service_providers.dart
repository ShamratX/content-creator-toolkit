import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/background_removal_service.dart';
import '../services/connectivity_service.dart';
import '../services/firestore_service.dart';
import '../services/functions_service.dart';
import '../services/remote_config_service.dart';
import '../services/storage_service.dart';
import '../services/subscription_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final firestoreServiceProvider = Provider<FirestoreService>((ref) => FirestoreService());
final storageServiceProvider = Provider<StorageService>((ref) => StorageService());
final functionsServiceProvider = Provider<FunctionsService>((ref) => FunctionsService());
final connectivityServiceProvider = Provider<ConnectivityService>((ref) => ConnectivityService());

final backgroundRemovalServiceProvider = Provider<BackgroundRemovalService>((ref) {
  final service = BackgroundRemovalService();
  ref.onDispose(service.dispose);
  return service;
});

/// Picks a photo from the gallery (null if cancelled). Overridable in tests.
final pickImageProvider = Provider<Future<File?> Function()>((ref) {
  return () async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
    return file == null ? null : File(file.path);
  };
});

final remoteConfigServiceProvider = Provider<RemoteConfigService>((ref) => RemoteConfigService());

final subscriptionServiceProvider = Provider<SubscriptionService>((ref) {
  final service = SubscriptionService(functionsService: ref.read(functionsServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});
