import '../../../../core/auth/env.dart';

class ContinueWatchingModel {
  final String id;
  final String title;
  final String subtitle; // Time remaining
  final double progress; // 0.0 to 1.0
  final String thumbnailUrl;
  final String videoUrl;
  final int duration; // Total duration in seconds
  final int watchedDuration; // Watched duration in seconds
  final DateTime lastWatchedAt;

  ContinueWatchingModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.thumbnailUrl,
    required this.videoUrl,
    required this.duration,
    required this.watchedDuration,
    required this.lastWatchedAt,
  });

  factory ContinueWatchingModel.fromJson(Map<String, dynamic> json) {
    String rawVideoUrl = json['videoUrl'] ?? '';
    String fullVideoUrl = rawVideoUrl;
    
    // If videoUrl is a relative path (starts with 'uploads/'), prepend base URL
    if (rawVideoUrl.isNotEmpty && !rawVideoUrl.startsWith('http')) {
      fullVideoUrl = '${Env.baseUrl}/$rawVideoUrl';
    }

    return ContinueWatchingModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      subtitle: json['subtitle'] ?? '',
      progress: (json['progress'] ?? 0.0).toDouble(),
      thumbnailUrl: json['thumbnailUrl'] ?? '',
      videoUrl: fullVideoUrl,
      duration: json['duration'] ?? 0,
      watchedDuration: json['watchedDuration'] ?? 0,
      lastWatchedAt: DateTime.parse(json['lastWatchedAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'progress': progress,
      'thumbnailUrl': thumbnailUrl,
      'videoUrl': videoUrl,
      'duration': duration,
      'watchedDuration': watchedDuration,
      'lastWatchedAt': lastWatchedAt.toIso8601String(),
    };
  }
}
