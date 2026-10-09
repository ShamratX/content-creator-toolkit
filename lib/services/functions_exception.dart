import 'package:cloud_functions/cloud_functions.dart';

/// Simplified, user-facing error surfaced from a Cloud Function call (§11:
/// "Something went wrong, try again" for a non-technical user, except for
/// the specific cases that deserve their own copy).
class FunctionsException implements Exception {
  final String message;
  final bool isLimitReached;

  const FunctionsException(this.message, {this.isLimitReached = false});

  factory FunctionsException.fromFirebase(FirebaseFunctionsException error) {
    switch (error.code) {
      case 'resource-exhausted':
        return const FunctionsException(
          'Daily limit reached — upgrade to Premium for unlimited use.',
          isLimitReached: true,
        );
      case 'unavailable':
        return FunctionsException(error.message ?? 'This tool isn\'t available yet.');
      case 'invalid-argument':
      case 'failed-precondition':
      case 'permission-denied':
        return FunctionsException(error.message ?? 'Please check your input and try again.');
      case 'unauthenticated':
        return const FunctionsException('Please sign in to continue.');
      default:
        return const FunctionsException('Something went wrong, try again.');
    }
  }
}
