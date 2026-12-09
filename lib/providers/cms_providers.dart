import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/env.dart';
import '../models/cms.dart';
import 'core_providers.dart';

const _configCacheKey = 'cms.app_global_config';

/// Global station config, polled every 30 s so `is_tv_live` and
/// `is_studio_line_open` reach open apps quickly. The last good copy is
/// cached on the device, so the app can start offline.
final configProvider = StreamProvider<AppConfig>((ref) async* {
  final api = ref.watch(directusApiProvider);
  final prefs = ref.watch(sharedPrefsProvider);

  String? lastSig;
  final cached = prefs.getString(_configCacheKey);
  if (cached != null) {
    try {
      lastSig = cached;
      yield AppConfig.fromJson(jsonDecode(cached) as Map<String, dynamic>);
    } catch (_) {
      lastSig = null;
    }
  }

  while (true) {
    try {
      final json = await api.getConfigJson();
      final sig = jsonEncode(json);
      if (sig != lastSig) {
        lastSig = sig;
        await prefs.setString(_configCacheKey, sig);
        yield AppConfig.fromJson(json);
      }
    } catch (_) {
      if (lastSig == null) rethrow; // first load failed and nothing cached
    }
    await Future<void>.delayed(Env.configPollInterval);
  }
});

final splashProvider = FutureProvider<SplashNotification?>((ref) => ref.watch(directusApiProvider).getActiveSplash());

final tickerProvider = StreamProvider<List<TickerItem>>((ref) {
  final api = ref.watch(directusApiProvider);
  return poll(api.getTicker, const Duration(minutes: 2), signature: (l) => l.map((t) => '${t.id}:${t.text}').join('|'));
});

final featuredArticlesProvider = FutureProvider<List<Article>>((ref) => ref.watch(directusApiProvider).getFeaturedArticles());

final articleProvider = FutureProvider.autoDispose.family<Article, int>((ref, id) => ref.watch(directusApiProvider).getArticle(id));

final advertsProvider = FutureProvider.family<List<Advert>, String>((ref, slot) => ref.watch(directusApiProvider).getAdverts(slot));

final pagesProvider = FutureProvider<List<AppPage>>((ref) => ref.watch(directusApiProvider).getPages());

AppPage? pageByNumber(List<AppPage>? pages, int number) {
  if (pages == null) return null;
  for (final p in pages) {
    if (p.pageNumber == number) return p;
  }
  return null;
}

final presentersProvider = FutureProvider<List<Presenter>>((ref) => ref.watch(directusApiProvider).getPresenters());

final eventsProvider = FutureProvider<List<EventPromo>>((ref) => ref.watch(directusApiProvider).getEvents());

// ---------------------------------------------------------------------------
// Infinite-scroll paging
// ---------------------------------------------------------------------------
class PagedState<T> {
  final List<T> items;
  final int page;
  final int total;
  final bool loading;
  final Object? error;
  const PagedState({this.items = const [], this.page = 0, this.total = -1, this.loading = false, this.error});

  bool get hasMore => total < 0 || items.length < total;
  bool get isInitialLoading => loading && items.isEmpty;

  PagedState<T> copyWith({List<T>? items, int? page, int? total, bool? loading, Object? error, bool clearError = false}) =>
      PagedState<T>(
        items: items ?? this.items,
        page: page ?? this.page,
        total: total ?? this.total,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
      );
}

abstract class PagedNotifier<T> extends Notifier<PagedState<T>> {
  /// Items requested on the first load, and on each later scroll.
  int get firstPageSize => 20;
  int get pageSize => 20;

  Future<PagedResult<T>> fetchItems({required int offset, required int limit});

  @override
  PagedState<T> build() {
    Future.microtask(loadMore);
    return PagedState<T>(loading: true);
  }

  bool _busy = false;
  int _generation = 0;

  Future<void> loadMore() async {
    final s = state;
    if (_busy || (s.page > 0 && !s.hasMore)) return;
    _busy = true;
    final gen = _generation;
    state = s.copyWith(loading: true, clearError: true);
    try {
      final res = await fetchItems(offset: s.items.length, limit: s.page == 0 ? firstPageSize : pageSize);
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(items: [...state.items, ...res.items], page: s.page + 1, total: res.total, loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(loading: false, error: e);
    } finally {
      if (gen == _generation) _busy = false;
    }
  }

  Future<void> refresh() async {
    _generation++;
    _busy = false;
    state = PagedState<T>(loading: true);
    await loadMore();
  }
}

/// News hub with desk-category filter.
class NewsFeedNotifier extends PagedNotifier<Article> {
  String _category = 'All';
  String get category => _category;

  void setCategory(String c) {
    if (c == _category) return;
    _category = c;
    refresh();
  }

  // Four stories on first load, then more as the reader scrolls.
  @override
  int get firstPageSize => 4;
  @override
  int get pageSize => 8;

  @override
  Future<PagedResult<Article>> fetchItems({required int offset, required int limit}) =>
      ref.read(directusApiProvider).getArticles(category: _category, offset: offset, limit: limit);
}

final newsFeedProvider = NotifierProvider<NewsFeedNotifier, PagedState<Article>>(NewsFeedNotifier.new);

class CatchupVideosNotifier extends PagedNotifier<CatchupVideo> {
  @override
  Future<PagedResult<CatchupVideo>> fetchItems({required int offset, required int limit}) =>
      ref.read(directusApiProvider).getCatchupVideos(offset: offset, limit: limit);
}

final catchupVideosProvider = NotifierProvider<CatchupVideosNotifier, PagedState<CatchupVideo>>(CatchupVideosNotifier.new);

class PodcastsNotifier extends PagedNotifier<Podcast> {
  @override
  Future<PagedResult<Podcast>> fetchItems({required int offset, required int limit}) =>
      ref.read(directusApiProvider).getPodcasts(offset: offset, limit: limit);
}

final podcastsProvider = NotifierProvider<PodcastsNotifier, PagedState<Podcast>>(PodcastsNotifier.new);
