import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/env.dart';
import '../models/cms.dart';

/// Unauthenticated Directus client (Public policy).
///
/// Every list query sends its own filters. On the Directus Core tier the server
/// ignores custom permission filters, so the app must never rely on the server
/// to hide drafts or inactive items.
class DirectusApi {
  DirectusApi([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: Env.cmsBaseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
              headers: {'Accept': 'application/json'},
            ));

  final Dio _dio;

  Future<dynamic> _get(String path, [Map<String, dynamic>? query]) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: _encode(query));
    return res.data?['data'];
  }

  Future<(dynamic, Map<String, dynamic>?)> _getWithMeta(String path, Map<String, dynamic> query) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: _encode(query));
    return (res.data?['data'], res.data?['meta'] as Map<String, dynamic>?);
  }

  Map<String, dynamic>? _encode(Map<String, dynamic>? q) =>
      q?.map((k, v) => MapEntry(k, v is Map || v is List ? jsonEncode(v) : v));

  List<Map<String, dynamic>> _list(dynamic data) =>
      data is List ? data.whereType<Map<String, dynamic>>().toList() : const [];

  // ---- app_global_config (singleton) ---------------------------------------
  Future<Map<String, dynamic>> getConfigJson() async {
    final data = await _get('/items/app_global_config');
    if (data is! Map<String, dynamic>) throw StateError('app_global_config is empty');
    return data;
  }

  // ---- splash_notifications -----------------------------------------------
  Future<SplashNotification?> getActiveSplash() async {
    final data = await _get('/items/splash_notifications', {
      'filter': {'is_active': {'_eq': true}},
      'sort': '-id',
      'limit': 1,
    });
    final list = _list(data);
    return list.isEmpty ? null : SplashNotification.fromJson(list.first);
  }

  // ---- news_ticker ---------------------------------------------------------
  Future<List<TickerItem>> getTicker() async {
    final data = await _get('/items/news_ticker', {
      'filter': {'is_active': {'_eq': true}},
      'sort': 'sort_order',
      'fields': 'id,headline_text',
      'limit': 30,
    });
    return _list(data).map(TickerItem.fromJson).where((t) => t.text.isNotEmpty).toList();
  }

  // ---- news_articles -------------------------------------------------------
  static const _articleListFields = 'id,title,subtitle,desk_category,author_name,featured_image,published_at';

  Future<PagedResult<Article>> getArticles({String category = 'All', int offset = 0, int limit = 20}) async {
    final filters = <Map<String, dynamic>>[
      {'status': {'_eq': 'published'}},
      if (category != 'All') {'desk_category': {'_eq': category}},
    ];
    final (data, meta) = await _getWithMeta('/items/news_articles', {
      'filter': {'_and': filters},
      'fields': _articleListFields,
      'sort': '-published_at',
      'limit': limit,
      'offset': offset,
      'meta': 'filter_count',
    });
    final items = _list(data).map(Article.fromJson).toList();
    final total = (meta?['filter_count'] as num?)?.toInt() ?? items.length;
    return PagedResult(items, total);
  }

  Future<List<Article>> getFeaturedArticles({int limit = 4}) async {
    final data = await _get('/items/news_articles', {
      'filter': {
        '_and': [
          {'status': {'_eq': 'published'}},
          {'is_featured_on_home': {'_eq': true}},
        ]
      },
      'fields': _articleListFields,
      'sort': '-published_at',
      'limit': limit,
    });
    return _list(data).map(Article.fromJson).toList();
  }

  Future<Article> getArticle(int id) async {
    // A list query with an id filter, so a draft id returns nothing on any tier.
    final data = await _get('/items/news_articles', {
      'filter': {
        '_and': [
          {'id': {'_eq': id}},
          {'status': {'_eq': 'published'}},
        ]
      },
      'limit': 1,
    });
    final list = _list(data);
    if (list.isEmpty) throw StateError('Article not found');
    return Article.fromJson(list.first);
  }

  // ---- advert_banners ------------------------------------------------------
  Future<List<Advert>> getAdverts(String slot) async {
    final data = await _get('/items/advert_banners', {
      'filter': {
        '_and': [
          {'is_active': {'_eq': true}},
          {'placement_slot': {'_eq': slot}},
          {
            '_or': [
              {'expiry_date': {'_null': true}},
              {'expiry_date': {'_gt': r'$NOW'}},
            ]
          },
        ]
      },
      'sort': '-id',
      'limit': 10,
    });
    return _list(data).map(Advert.fromJson).where((a) => a.image != null).toList();
  }

  // ---- app_pages -----------------------------------------------------------
  Future<List<AppPage>> getPages() async {
    final data = await _get('/items/app_pages', {
      'filter': {'is_visible': {'_eq': true}},
      'sort': 'page_number',
      'limit': 50,
    });
    return _list(data).map(AppPage.fromJson).toList();
  }

  // ---- catchup_videos / podcasts / events ----------------------------------
  Future<PagedResult<CatchupVideo>> getCatchupVideos({int offset = 0, int limit = 20}) async {
    final (data, meta) = await _getWithMeta('/items/catchup_videos', {
      'sort': '-published_at',
      'limit': limit,
      'offset': offset,
      'meta': 'filter_count',
    });
    final items = _list(data).map(CatchupVideo.fromJson).where((v) => v.url.isNotEmpty).toList();
    return PagedResult(items, (meta?['filter_count'] as num?)?.toInt() ?? items.length);
  }

  Future<PagedResult<Podcast>> getPodcasts({int offset = 0, int limit = 20}) async {
    final (data, meta) = await _getWithMeta('/items/podcasts_catchup', {
      'sort': '-published_at',
      'limit': limit,
      'offset': offset,
      'meta': 'filter_count',
    });
    final items = _list(data).map(Podcast.fromJson).where((p) => p.audioUrl.isNotEmpty).toList();
    return PagedResult(items, (meta?['filter_count'] as num?)?.toInt() ?? items.length);
  }

  Future<List<EventPromo>> getEvents() async {
    final data = await _get('/items/events_promotions', {
      'filter': {
        '_or': [
          {'event_date': {'_null': true}},
          {'event_date': {'_gte': r'$NOW(-1 day)'}},
        ]
      },
      'sort': 'event_date',
      'limit': 50,
    });
    return _list(data).map(EventPromo.fromJson).toList();
  }

  // ---- presenters ----------------------------------------------------------
  Future<List<Presenter>> getPresenters() async {
    final data = await _get('/items/presenters', {
      'filter': {'is_active': {'_eq': true}},
      'sort': 'sort_order,name',
      'limit': 30,
    });
    return _list(data).map(Presenter.fromJson).where((p) => p.name.isNotEmpty).toList();
  }

  // ---- listener_requests (public create) -----------------------------------
  Future<void> submitRequest(ListenerRequest req) async {
    await _dio.post<dynamic>('/items/listener_requests', data: req.toJson());
  }
}
