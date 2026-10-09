import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

/// Resumable uploads to the user's own Storage paths (§11, §16 — rules cap
/// size/type; this just drives the upload and progress).
class StorageService {
  StorageService({FirebaseStorage? storage}) : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  /// Uploads [file] to users/{uid}/uploads/{fileName} and returns the
  /// Storage path (not a download URL — Cloud Functions read it directly).
  Stream<double> uploadImage({
    required String uid,
    required File file,
    required String fileName,
    required void Function(String storagePath) onComplete,
    required void Function(Object error) onError,
  }) {
    final path = 'users/$uid/uploads/$fileName';
    final ref = _storage.ref(path);
    final task = ref.putFile(file, SettableMetadata(contentType: 'image/jpeg'));

    final controller = _progressController(task, onComplete: () => onComplete(path), onError: onError);
    return controller;
  }

  Stream<double> uploadAudio({
    required String uid,
    required File file,
    required String fileName,
    required void Function(String storagePath) onComplete,
    required void Function(Object error) onError,
  }) {
    final path = 'users/$uid/audio_uploads/$fileName';
    final ref = _storage.ref(path);
    final task = ref.putFile(file, SettableMetadata(contentType: 'audio/mpeg'));
    return _progressController(task, onComplete: () => onComplete(path), onError: onError);
  }

  Stream<double> _progressController(
    UploadTask task, {
    required void Function() onComplete,
    required void Function(Object error) onError,
  }) async* {
    try {
      await for (final snapshot in task.snapshotEvents) {
        if (snapshot.totalBytes > 0) {
          yield snapshot.bytesTransferred / snapshot.totalBytes;
        }
        if (snapshot.state == TaskState.success) {
          onComplete();
        }
      }
    } catch (error) {
      onError(error);
    }
  }

  Future<void> cancelUpload(UploadTask task) => task.cancel();
}
