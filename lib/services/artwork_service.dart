import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/env.dart';
import '../core/util.dart';

/// Album art lookup for the hero player. LibreTime's public API carries no
/// artwork, so this queries the iTunes Search API (free, no key) and caches
/// the results. Any failure returns null, and the UI falls back to the show
/// image and then the station logo.
class ArtworkService {
  ArtworkService([Dio? dio])
      : _dio = dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 5), receiveTimeout: const Duration(seconds: 5)));

  final Dio _dio;
  final _cache = <String, String?>{};

  Future<String?> lookup(String artist, String title) async {
    if (title.isEmpty) return null;
    final key = '${artist.toLowerCase()}|${title.toLowerCase()}';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      // iTunes answers with text/javascript, so decode the JSON manually.
      final res = await _dio.get<String>(
        kIsWeb ? '${Env.webProxyBase}/itunes/search' : 'https://itunes.apple.com/search',
        queryParameters: {'term': '$artist $title'.trim(), 'entity': 'song', 'limit': 1},
        options: Options(responseType: ResponseType.plain),
      );
      final body = jsonDecode(res.data ?? '{}') as Map<String, dynamic>;
      final results = body['results'] as List? ?? const [];
      final url = results.isEmpty ? null : (results.first['artworkUrl100'] as String?)?.replaceAll('100x100', '600x600');
      if (_cache.length > 200) _cache.clear();
      return _cache[key] = webSafeUrl(url);
    } catch (_) {
      return _cache[key] = null;
    }
  }
}
