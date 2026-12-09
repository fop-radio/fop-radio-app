import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/media.dart';
import '../services/youtube_service.dart';
import 'cms_providers.dart';

class YoutubeFeedState {
  final List<VideoItem> items;
  final String? nextToken;
  final bool loading;
  final bool configured;
  final bool done;
  final Object? error;
  const YoutubeFeedState({
    this.items = const [],
    this.nextToken,
    this.loading = false,
    this.configured = true,
    this.done = false,
    this.error,
  });
}

/// Paged uploads from `youtube_channel_id` (YouTube Data API v3).
class YoutubeFeedNotifier extends Notifier<YoutubeFeedState> {
  YoutubeService? _svc;
  String? _channel;
  bool _busy = false;

  @override
  YoutubeFeedState build() {
    final creds = ref.watch(configProvider.select((c) => (c.value?.youtubeChannelId, c.value?.youtubeApiKey)));
    _busy = false;
    if (creds.$1 == null || creds.$2 == null) {
      _svc = null;
      return const YoutubeFeedState(configured: false);
    }
    _channel = creds.$1;
    _svc = YoutubeService(creds.$2!);
    Future.microtask(loadMore);
    return const YoutubeFeedState(loading: true);
  }

  Future<void> loadMore() async {
    final svc = _svc;
    if (svc == null || _busy || state.done) return;
    _busy = true;
    state = YoutubeFeedState(items: state.items, nextToken: state.nextToken, loading: true);
    try {
      final (items, next) = await svc.uploads(_channel!, pageToken: state.nextToken);
      if (!ref.mounted || svc != _svc) return;
      state = YoutubeFeedState(items: [...state.items, ...items], nextToken: next, done: next == null);
    } catch (e) {
      if (!ref.mounted || svc != _svc) return;
      state = YoutubeFeedState(items: state.items, nextToken: state.nextToken, error: e);
    } finally {
      _busy = false;
    }
  }
}

final youtubeFeedProvider = NotifierProvider<YoutubeFeedNotifier, YoutubeFeedState>(YoutubeFeedNotifier.new);
