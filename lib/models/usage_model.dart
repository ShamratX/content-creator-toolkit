/// Mirrors usage/{uid}/daily/{date} (§3). Display-only — the client never
/// enforces the limit itself, Cloud Functions do (§3, §16).
class DailyUsage {
  final int captionsUsed;
  final int videosUsed;
  final int imagesUsed;
  final int ttsUsed;

  const DailyUsage({
    required this.captionsUsed,
    required this.videosUsed,
    required this.imagesUsed,
    required this.ttsUsed,
  });

  static const empty = DailyUsage(captionsUsed: 0, videosUsed: 0, imagesUsed: 0, ttsUsed: 0);

  factory DailyUsage.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return empty;
    return DailyUsage(
      captionsUsed: (data['captions_used'] as num?)?.toInt() ?? 0,
      videosUsed: (data['videos_used'] as num?)?.toInt() ?? 0,
      imagesUsed: (data['images_used'] as num?)?.toInt() ?? 0,
      ttsUsed: (data['tts_used'] as num?)?.toInt() ?? 0,
    );
  }
}

enum ToolKind { caption, video, image, tts }

extension ToolKindField on ToolKind {
  String get key => switch (this) {
    ToolKind.caption => 'caption',
    ToolKind.video => 'video',
    ToolKind.image => 'image',
    ToolKind.tts => 'tts',
  };
}
