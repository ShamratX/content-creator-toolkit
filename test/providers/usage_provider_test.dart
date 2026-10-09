import 'package:flutter_test/flutter_test.dart';

import 'package:content_creator_toolkit/models/usage_model.dart';
import 'package:content_creator_toolkit/providers/usage_provider.dart';

void main() {
  group('hasReachedLimit', () {
    const usage = DailyUsage(captionsUsed: 5, videosUsed: 1, imagesUsed: 2, ttsUsed: 0);

    test('is false for a premium user regardless of usage', () {
      expect(hasReachedLimit(usage, ToolKind.caption, 5, true), false);
    });

    test('is true when used equals the limit', () {
      expect(hasReachedLimit(usage, ToolKind.caption, 5, false), true);
    });

    test('is false when used is below the limit', () {
      expect(hasReachedLimit(usage, ToolKind.image, 3, false), false);
    });

    test('checks the right counter per tool', () {
      expect(hasReachedLimit(usage, ToolKind.video, 1, false), true);
      expect(hasReachedLimit(usage, ToolKind.tts, 1, false), false);
    });
  });
}
