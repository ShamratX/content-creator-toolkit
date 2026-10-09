import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/background_removal_service.dart';
import '../services/connectivity_service.dart';
import '../services/download_service.dart';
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

/// Picks a photo from the gallery or camera (null if cancelled). Overridable in tests.
final pickImageProvider = Provider<Future<File?> Function(ImageSource source)>((ref) {
  return (source) async {
    final file = await ImagePicker().pickImage(source: source, imageQuality: 90);
    return file == null ? null : File(file.path);
  };
});

/// Picks an audio file for "Upload my own" music (§5). Overridable in tests.
final pickAudioProvider = Provider<Future<File?> Function()>((ref) {
  return () async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    final path = result?.files.single.path;
    return path == null ? null : File(path);
  };
});

final downloadServiceProvider = Provider<DownloadService>((ref) => DownloadService());

final remoteConfigServiceProvider = Provider<RemoteConfigService>((ref) => RemoteConfigService());

final subscriptionServiceProvider = Provider<SubscriptionService>((ref) {
  final service = SubscriptionService(functionsService: ref.read(functionsServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});
