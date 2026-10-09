import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:image/image.dart' as img;

enum BackgroundStyle { blur, solidColor }

/// Phase 1 fallback for Tool 3 (§6): on-device background removal via
/// ML Kit Selfie Segmentation, composited with a blur or solid color —
/// zero cost, no network call. The full AI-generated-background path
/// activates server-side once apis_enabled=true (§12).
class BackgroundRemovalService {
  final _segmenter = SelfieSegmenter(mode: SegmenterMode.single, enableRawSizeMask: true);

  /// Returns JPEG-encoded bytes of the composited result.
  Future<Uint8List> process({
    required File imageFile,
    required BackgroundStyle style,
    int solidColorValue = 0xFF1A1B20,
  }) async {
    final inputImage = InputImage.fromFile(imageFile);
    final mask = await _segmenter.processImage(inputImage);
    if (mask == null) {
      throw StateError('Segmentation failed — no mask returned.');
    }

    final original = img.decodeImage(await imageFile.readAsBytes());
    if (original == null) {
      throw StateError('Could not decode the selected image.');
    }

    final resized = img.copyResize(original, width: mask.width, height: mask.height);
    final background = style == BackgroundStyle.blur
        ? img.gaussianBlur(img.copyResize(original, width: mask.width, height: mask.height), radius: 18)
        : img.fill(
            img.Image(width: mask.width, height: mask.height),
            color: img.ColorRgb8((solidColorValue >> 16) & 0xFF, (solidColorValue >> 8) & 0xFF, solidColorValue & 0xFF),
          );

    final composited = img.Image(width: mask.width, height: mask.height);
    final confidences = mask.confidences;
    for (var y = 0; y < mask.height; y++) {
      for (var x = 0; x < mask.width; x++) {
        final confidence = confidences[y * mask.width + x]; // 1.0 = foreground (person)
        final fg = resized.getPixel(x, y);
        final bg = background.getPixel(x, y);
        final r = (fg.r * confidence + bg.r * (1 - confidence)).round();
        final g = (fg.g * confidence + bg.g * (1 - confidence)).round();
        final b = (fg.b * confidence + bg.b * (1 - confidence)).round();
        composited.setPixelRgb(x, y, r, g, b);
      }
    }

    return img.encodeJpg(composited, quality: 90);
  }

  void dispose() {
    _segmenter.close();
  }
}
