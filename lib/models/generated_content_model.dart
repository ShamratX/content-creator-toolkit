import 'package:cloud_firestore/cloud_firestore.dart';

enum OutputType { text, video, image, audio }

OutputType outputTypeFromString(String value) => switch (value) {
  'video' => OutputType.video,
  'image' => OutputType.image,
  'audio' => OutputType.audio,
  _ => OutputType.text,
};

/// Mirrors generated_content/{uid}/items/{contentId} (§3).
class GeneratedContentItem {
  final String id;
  final String tool;
  final String inputPrompt;
  final String outputUrl;
  final OutputType outputType;
  final bool isPremiumOutput;
  final DateTime createdAt;
  final int fileSizeBytes;

  const GeneratedContentItem({
    required this.id,
    required this.tool,
    required this.inputPrompt,
    required this.outputUrl,
    required this.outputType,
    required this.isPremiumOutput,
    required this.createdAt,
    required this.fileSizeBytes,
  });

  factory GeneratedContentItem.fromFirestore(String id, Map<String, dynamic> data) {
    return GeneratedContentItem(
      id: id,
      tool: data['tool'] as String? ?? '',
      inputPrompt: data['inputPrompt'] as String? ?? '',
      outputUrl: data['outputUrl'] as String? ?? '',
      outputType: outputTypeFromString(data['outputType'] as String? ?? 'text'),
      isPremiumOutput: data['isPremiumOutput'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      fileSizeBytes: (data['fileSizeBytes'] as num?)?.toInt() ?? 0,
    );
  }
}
