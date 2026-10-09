import 'package:connectivity_plus/connectivity_plus.dart';

/// §11: detect no-internet so Generate buttons can be disabled with a
/// banner instead of letting a call fail silently.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity}) : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Stream<bool> watchIsOnline() {
    return _connectivity.onConnectivityChanged.map(_isOnline);
  }

  Future<bool> isOnlineNow() async {
    final results = await _connectivity.checkConnectivity();
    return _isOnline(results);
  }

  bool _isOnline(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }
}
