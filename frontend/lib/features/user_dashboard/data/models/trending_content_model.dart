import '../../../../core/auth/env.dart';

class TrendingContentModel {
  final String id;
  final String title;
  final String genre;
  final String thumbnailUrl;
  final String videoUrl;
  final int views;
  final int likes;
  final DateTime createdAt;
  final String uploaderName;
  final bool isShort;

  TrendingContentModel({
    required this.id,
    required this.title,
    required this.genre,
    required this.thumbnailUrl,
    required this.videoUrl,
    required this.views,
    required this.likes,
    required this.createdAt,
    required this.uploaderName,
    this.isShort = false,
  });

  factory TrendingContentModel.fromJson(Map<String, dynamic> json) {
    String rawVideoUrl = (json['videoUrl'] ?? json['url'] ?? '').toString().trim();
    rawVideoUrl = rawVideoUrl.replaceAll('`', '').trim();
    String fullVideoUrl = rawVideoUrl;
    
    // If videoUrl is a relative path (starts with 'uploads/'), prepend base URL
    if (rawVideoUrl.isNotEmpty && !rawVideoUrl.startsWith('http')) {
      fullVideoUrl = '${Env.baseUrl}/$rawVideoUrl';
      // Debug print removed
      // Debug print removed
      // Debug print removed
      // Debug print removed
    }

    final isShortRaw = json['isShort'] ?? json['IsShort'];
    final isShort = isShortRaw is bool
        ? isShortRaw
        : isShortRaw is num
            ? isShortRaw != 0
            : (isShortRaw is String
                ? (isShortRaw.toLowerCase() == 'true' || isShortRaw == '1')
                : false);

    String rawThumb = (json['thumbnailUrl'] ?? json['ThumbnailUrl'] ?? '').toString().trim();
    rawThumb = rawThumb.replaceAll('`', '').trim();

    final views = json['views'] is num
        ? (json['views'] as num).toInt()
        : int.tryParse((json['views'] ?? json['Views'] ?? '0').toString()) ?? 0;

    final likes = json['likes'] is num
        ? (json['likes'] as num).toInt()
        : int.tryParse((json['likes'] ?? json['Likes'] ?? '0').toString()) ?? 0;

    return TrendingContentModel(
      id: (json['id'] ?? json['Id'] ?? '').toString(),
      title: (json['title'] ?? json['Title'] ?? '').toString(),
      genre: (json['genre'] ?? json['Genre'] ?? '').toString(),
      thumbnailUrl: rawThumb,
      videoUrl: fullVideoUrl,
      views: views,
      likes: likes,
      createdAt: DateTime.parse((json['createdAt'] ?? json['CreatedAt'] ?? DateTime.now().toIso8601String()).toString()),
      uploaderName: (json['uploaderName'] ?? json['UploaderName'] ?? json['uploadedBy'] ?? 'Unknown').toString(),
      isShort: isShort,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'genre': genre,
      'thumbnailUrl': thumbnailUrl,
      'videoUrl': videoUrl,
      'views': views,
      'likes': likes,
      'createdAt': createdAt.toIso8601String(),
      'uploaderName': uploaderName,
      'isShort': isShort,
    };
  }
}
