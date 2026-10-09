import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// "Download" for generated files (§5–§7): fetches the output and opens the
/// system save dialog so the user picks where it goes. No storage
/// permission is needed — the platform dialog grants access to that one file.
class DownloadService {
  DownloadService({Future<Uint8List> Function(Uri url)? fetch, Future<String?> Function(String, Uint8List)? save})
    : _fetch = fetch ?? _httpGet,
      _save = save ?? _saveWithDialog;

  final Future<Uint8List> Function(Uri url) _fetch;
  final Future<String?> Function(String fileName, Uint8List bytes) _save;

  /// Returns true if saved, false if the user cancelled. Throws on network failure.
  Future<bool> saveFromUrl({required String url, required String fileName}) async {
    final bytes = await _fetch(Uri.parse(url));
    final path = await _save(fileName, bytes);
    return path != null;
  }

  static Future<String?> _saveWithDialog(String fileName, Uint8List bytes) {
    return FilePicker.platform.saveFile(dialogTitle: 'Save to device', fileName: fileName, bytes: bytes);
  }

  static Future<Uint8List> _httpGet(Uri url) async {
    final client = HttpClient();
    try {
      final response = await (await client.getUrl(url)).close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Download failed (${response.statusCode})', uri: url);
      }
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return builder.takeBytes();
    } finally {
      client.close();
    }
  }
}
