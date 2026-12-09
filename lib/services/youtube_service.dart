import 'package:dio/dio.dart';

import '../core/util.dart';
import '../models/media.dart';

/// YouTube Data API v3. Uses the channel's "uploads" playlist
/// (1 quota unit per page) rather than search.list (100 units).
class YoutubeService {
  YoutubeService(this.apiKey, [Dio? dio])
      : _dio = dio ?? Dio(BaseOptions(baseUrl: 'https://www.googleapis.com/youtube/v3'));

  final String apiKey;
  final Dio _dio;
  final _uploadsCache = <String, String>{};

  Future<String> _uploadsPlaylist(String channelId) async {
    final cached = _uploadsCache[channelId];
    if (cached != null) return cached;
    final res = await _dio.get<Map<String, dynamic>>('/channels', queryParameters: {
      'part': 'contentDetails',
      'id': channelId,
      'key': apiKey,
    });
    final items = res.data?['items'] as List? ?? const [];
    if (items.isEmpty) throw StateError('YouTube channel not found');
    final id = items.first['contentDetails']['relatedPlaylists']['uploads'] as String;
    return _uploadsCache[channelId] = id;
  }

  /// Returns a page of videos and the token for the next page (null at end).
  Future<(List<VideoItem>, String?)> uploads(String channelId, {String? pageToken}) async {
    final playlistId = await _uploadsPlaylist(channelId);
    final res = await _dio.get<Map<String, dynamic>>('/playlistItems', queryParameters: {
      'part': 'snippet',
      'playlistId': playlistId,
      'maxResults': 20,
      if (pageToken != null) 'pageToken': pageToken,
      'key': apiKey,
    });
    final items = (res.data?['items'] as List? ?? const []).map((raw) {
      final s = raw['snippet'] as Map<String, dynamic>;
      final thumbs = s['thumbnails'] as Map<String, dynamic>? ?? const {};
      final thumb = (thumbs['high'] ?? thumbs['medium'] ?? thumbs['default']) as Map?;
      return VideoItem(
        kind: VideoKind.youtube,
        id: (s['resourceId'] as Map)['videoId'] as String,
        title: decodeEntities(s['title'] as String?),
        description: s['description'] as String?,
        thumbnailUrl: thumb?['url'] as String?,
        publishedAt: parseDate(s['publishedAt']),
      );
    }).where((v) => v.title != 'Private video' && v.title != 'Deleted video').toList();
    return (items, res.data?['nextPageToken'] as String?);
  }
}
