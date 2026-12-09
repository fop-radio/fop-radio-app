import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/util.dart';
import '../models/media.dart';

/// LibreTime legacy public API:
///   GET {base}/live-info-v2   current / previous / next track and show
///   GET {base}/week-info      this week's and next week's schedule
///
/// `base` is `libretime_api_base_url` from the CMS, e.g. https://radio.domain.com/api
/// For the PWA, add the app's origin to LibreTime's `allowed_cors_origins`.
class LibretimeService {
  LibretimeService(this.baseUrl, [Dio? dio])
      : _dio = dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 10))) {
    // On the PWA, LibreTime is read through the CMS proxy (it sends no CORS
    // headers), and show images are rewritten to the same proxy.
    ShowInfo.imageRewriter = (u) => webSafeUrl(u, libretimeBase: baseUrl);
  }

  final String baseUrl;
  final Dio _dio;

  String get _base {
    final b = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return kIsWeb ? (webSafeUrl(b, libretimeBase: b) ?? b) : b;
  }

  Future<LiveInfo> liveInfo() async {
    final res = await _dio.get<Map<String, dynamic>>('$_base/live-info-v2');
    return LiveInfo.fromJson(res.data ?? const {});
  }

  static const _days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

  /// Returns the next 7 days (today first) mapped to their shows.
  Future<List<(DateTime, List<ShowInfo>)>> weekAhead() async {
    final res = await _dio.get<Map<String, dynamic>>('$_base/week-info');
    final data = res.data ?? const {};
    final today = DateTime.now();
    final out = <(DateTime, List<ShowInfo>)>[];
    for (var i = 0; i < 7; i++) {
      final date = DateTime(today.year, today.month, today.day).add(Duration(days: i));
      final dayName = _days[date.weekday - 1];
      // LibreTime weeks run Monday-Sunday. Days earlier in the week than today
      // fall into next week, which week-info returns as "nextmonday" etc.
      final key = date.weekday < today.weekday ? 'next$dayName' : dayName;
      final raw = data[key];
      final shows = raw is List ? raw.map(ShowInfo.fromJson).whereType<ShowInfo>().toList() : <ShowInfo>[];
      shows.sort((a, b) => (a.starts ?? date).compareTo(b.starts ?? date));
      out.add((date, shows));
    }
    return out;
  }
}
