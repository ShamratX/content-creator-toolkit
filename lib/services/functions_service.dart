import 'package:cloud_functions/cloud_functions.dart';

import 'functions_exception.dart';

/// Thin wrapper over every Cloud Function the app calls. Each tool screen
/// depends on this (mockable in tests), never on `FirebaseFunctions`
/// directly — the client never calls a paid API itself (§2, §16).
class FunctionsService {
  FunctionsService({FirebaseFunctions? functions}) : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final callable = _functions.httpsCallable(name);
      final result = await callable.call(data);
      return _jsonMap(result.data);
    } on FirebaseFunctionsException catch (error) {
      throw FunctionsException.fromFirebase(error);
    }
  }

  Future<List<Map<String, dynamic>>> generateCaptions({
    required String topic,
    required String style,
    required String platform,
  }) async {
    final result = await _call('generateCaptions', {'topic': topic, 'style': style, 'platform': platform});
    return (result['captions'] as List).cast<Map<String, dynamic>>();
  }

  Future<String> generateSpeech({
    required String text,
    required String languageCode,
    required String voiceId,
    required double speed,
    required String pitch,
  }) async {
    final result = await _call('generateSpeech', {
      'text': text,
      'languageCode': languageCode,
      'voiceId': voiceId,
      'speed': speed,
      'pitch': pitch,
    });
    return result['outputUrl'] as String;
  }

  Future<String> generateImageFromPrompt({
    required String uploadedImagePath,
    required String prompt,
    required String strength,
    required bool alreadyProcessedLocally,
  }) async {
    final result = await _call('generateImageFromPrompt', {
      'uploadedImagePath': uploadedImagePath,
      'prompt': prompt,
      'strength': strength,
      'alreadyProcessedLocally': alreadyProcessedLocally,
    });
    return result['outputUrl'] as String;
  }

  Future<String> startVideoJob({
    required String prompt,
    required int duration,
    required String style,
    required String musicChoice,
    String? customMusicPath,
  }) async {
    final result = await _call('startVideoJob', {
      'prompt': prompt,
      'duration': duration,
      'style': style,
      'musicChoice': musicChoice,
      'customMusicPath': ?customMusicPath,
    });
    return result['jobId'] as String;
  }

  /// §5 Trim: server-side cut of a finished video; returns the new file's URL.
  Future<String> trimVideo({required String jobId, required double startSeconds, required double endSeconds}) async {
    final result = await _call('trimVideo', {'jobId': jobId, 'startSeconds': startSeconds, 'endSeconds': endSeconds});
    return result['outputUrl'] as String;
  }

  Future<Map<String, dynamic>> getVideoJobStatus(String jobId) {
    return _call('getVideoJobStatus', {'jobId': jobId});
  }

  Future<Map<String, dynamic>> verifyAndActivateSubscription(String purchaseToken) {
    return _call('verifyAndActivateSubscription', {'purchaseToken': purchaseToken});
  }

  Future<void> deleteAccount() => _call('deleteAccount', {});
}

/// On a device, callable results arrive through the platform channel as
/// `Map<Object?, Object?>` / `List<Object?>` all the way down, so a
/// shallow cast like `as Map<String, dynamic>` on a nested value throws.
/// Convert the whole tree to plain JSON-shaped Dart types once, here.
Map<String, dynamic> _jsonMap(Object? data) => _json(data) as Map<String, dynamic>;

Object? _json(Object? value) {
  if (value is Map) return value.map((key, v) => MapEntry(key.toString(), _json(v)));
  if (value is List) return value.map(_json).toList();
  return value;
}
