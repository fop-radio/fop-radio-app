import '../core/util.dart';

/// A track as reported by LibreTime or ICY metadata.
class TrackInfo {
  final String title;
  final String artist;
  final DateTime? starts;
  final DateTime? ends;
  const TrackInfo({required this.title, required this.artist, this.starts, this.ends});

  String get key => '${artist.toLowerCase()}|${title.toLowerCase()}';
  String get display => artist.isEmpty ? title : '$artist - $title';

  /// Parses "Artist - Title" strings (ICY StreamTitle, LibreTime "name").
  factory TrackInfo.fromCombined(String raw, {DateTime? starts, DateTime? ends}) {
    final s = decodeEntities(raw);
    final i = s.indexOf(' - ');
    if (i > 0) {
      return TrackInfo(artist: s.substring(0, i).trim(), title: s.substring(i + 3).trim(), starts: starts, ends: ends);
    }
    return TrackInfo(title: s, artist: '', starts: starts, ends: ends);
  }

  static TrackInfo? fromLibretime(dynamic j) {
    if (j is! Map) return null;
    final starts = parseDate(j['starts']);
    final ends = parseDate(j['ends']);
    final meta = j['metadata'];
    if (meta is Map) {
      final t = decodeEntities(meta['track_title']?.toString());
      final a = decodeEntities(meta['artist_name']?.toString());
      if (t.isNotEmpty) return TrackInfo(title: t, artist: a, starts: starts, ends: ends);
    }
    final name = j['name']?.toString() ?? '';
    if (name.isEmpty) return null;
    return TrackInfo.fromCombined(name, starts: starts, ends: ends);
  }
}

/// A show from LibreTime live-info-v2 or week-info.
class ShowInfo {
  /// Set by LibretimeService so show images load through the PWA proxy.
  static String? Function(String? url) imageRewriter = (u) => u;

  final String name;
  final String? description;
  final String? imageUrl;
  final DateTime? starts;
  final DateTime? ends;
  final String? url;
  const ShowInfo({required this.name, this.description, this.imageUrl, this.starts, this.ends, this.url});

  static ShowInfo? fromJson(dynamic j) {
    if (j is! Map) return null;
    final name = decodeEntities(j['name']?.toString());
    if (name.isEmpty) return null;
    final img = j['image_path']?.toString();
    return ShowInfo(
      name: name,
      description: decodeEntities(j['description']?.toString()),
      imageUrl: (img != null && img.startsWith('http')) ? imageRewriter(img) : null,
      starts: parseDate(j['starts'] ?? j['start_timestamp']),
      ends: parseDate(j['ends'] ?? j['end_timestamp']),
      url: j['url']?.toString(),
    );
  }

  bool get isOnAirNow {
    final now = DateTime.now();
    return starts != null && ends != null && now.isAfter(starts!) && now.isBefore(ends!);
  }
}

class LiveInfo {
  final TrackInfo? previous;
  final TrackInfo? current;
  final TrackInfo? next;
  final ShowInfo? currentShow;
  final List<ShowInfo> nextShows;
  const LiveInfo({this.previous, this.current, this.next, this.currentShow, this.nextShows = const []});

  factory LiveInfo.fromJson(Map<String, dynamic> j) {
    final tracks = j['tracks'] is Map ? j['tracks'] as Map : const {};
    final shows = j['shows'] is Map ? j['shows'] as Map : const {};
    final nextList = shows['next'] is List ? shows['next'] as List : const [];
    return LiveInfo(
      previous: TrackInfo.fromLibretime(tracks['previous']),
      current: TrackInfo.fromLibretime(tracks['current']),
      next: TrackInfo.fromLibretime(tracks['next']),
      currentShow: ShowInfo.fromJson(shows['current']),
      nextShows: nextList.map(ShowInfo.fromJson).whereType<ShowInfo>().toList(),
    );
  }
}

/// What the Hero player shows.
class NowPlaying {
  final String title;
  final String artist;
  final String? showName;
  final String? artUrl;

  /// True when [artUrl] is a show or station logo (any shape), which must be
  /// shown whole ("contain"); square album art fills the circle ("cover").
  final bool artIsLogo;
  const NowPlaying({required this.title, required this.artist, this.showName, this.artUrl, this.artIsLogo = false});
}

enum VideoKind { youtube, custom }

class VideoItem {
  final VideoKind kind;
  final String id; // YouTube video id or CMS id
  final String title;
  final String? thumbnailUrl;
  final String? streamUrl;
  final String? description;
  final DateTime? publishedAt;
  const VideoItem({
    required this.kind,
    required this.id,
    required this.title,
    this.thumbnailUrl,
    this.streamUrl,
    this.description,
    this.publishedAt,
  });
}
