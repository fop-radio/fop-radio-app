import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/env.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../models/media.dart';
import '../services/audio_handler.dart';
import '../services/libretime_service.dart';
import 'cms_providers.dart';
import 'core_providers.dart';

// ---------------------------------------------------------------------------
// Raw engine state
// ---------------------------------------------------------------------------
final playbackStateProvider = StreamProvider<PlaybackState>((ref) => ref.watch(audioHandlerProvider).playbackState);
final mediaItemProvider = StreamProvider<MediaItem?>((ref) => ref.watch(audioHandlerProvider).mediaItem);
final playbackSourceProvider = StreamProvider<PlaybackSource>((ref) => ref.watch(audioHandlerProvider).source);
final icyTitleProvider = StreamProvider<String?>((ref) => ref.watch(audioHandlerProvider).icyTitle);
final positionProvider = StreamProvider.autoDispose<Duration>((ref) => ref.watch(audioHandlerProvider).positionStream);

// ---------------------------------------------------------------------------
// Settings (stream quality)
// ---------------------------------------------------------------------------
class AppSettings {
  final bool dataSaver;
  const AppSettings({this.dataSaver = false});
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _kDataSaver = 'settings.data_saver';

  @override
  AppSettings build() => AppSettings(dataSaver: ref.read(sharedPrefsProvider).getBool(_kDataSaver) ?? false);

  Future<void> setDataSaver(bool on) async {
    if (on == state.dataSaver) return;
    state = AppSettings(dataSaver: on);
    await ref.read(sharedPrefsProvider).setBool(_kDataSaver, on);
    await ref.read(audioControllerProvider).applyQualityChange();
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// ---------------------------------------------------------------------------
// LibreTime: live info, now playing, history, schedule
// ---------------------------------------------------------------------------
final _libretimeBaseProvider = Provider<String?>((ref) => ref.watch(configProvider.select((c) => c.value?.libretimeApiBaseUrl)));

final libretimeServiceProvider = Provider<LibretimeService?>((ref) {
  final base = ref.watch(_libretimeBaseProvider);
  return base == null ? null : LibretimeService(base);
});

final liveInfoProvider = StreamProvider<LiveInfo?>((ref) async* {
  final svc = ref.watch(libretimeServiceProvider);
  if (svc == null) {
    yield null;
    return;
  }
  while (true) {
    try {
      yield await svc.liveInfo();
    } catch (_) {
      yield null; // fall back to ICY metadata
    }
    await Future<void>.delayed(Env.nowPlayingPollInterval);
  }
});

final scheduleProvider = FutureProvider.autoDispose<List<(DateTime, List<ShowInfo>)>>((ref) async {
  final svc = ref.watch(libretimeServiceProvider);
  if (svc == null) return const [];
  return svc.weekAhead();
});

final artworkProvider = FutureProvider.family<String?, (String, String)>(
  (ref, key) => ref.watch(artworkServiceProvider).lookup(key.$1, key.$2),
);

/// The hero player metadata. LibreTime comes first, then RSAS ICY metadata,
/// then the show name or station name.
final nowPlayingProvider = Provider<NowPlaying>((ref) {
  final cfg = ref.watch(configProvider).value;
  final live = ref.watch(liveInfoProvider).value;
  final icy = ref.watch(icyTitleProvider).value;

  TrackInfo? track = live?.current;
  if (track == null && icy != null && icy.isNotEmpty) track = TrackInfo.fromCombined(icy);
  final show = live?.currentShow;

  String? art;
  if (track != null && track.title.isNotEmpty) {
    art = ref.watch(artworkProvider((track.artist, track.title))).value;
  }
  final isLogo = art == null;
  art ??= show?.imageUrl ?? assetUrl(cfg?.stationLogo, width: 600, fit: 'contain');

  return NowPlaying(
    title: track?.title ?? show?.name ?? cfg?.stationName ?? '',
    artist: track?.artist ?? (show != null ? 'On air now' : 'Live radio'),
    showName: show?.name,
    artUrl: art,
    artIsLogo: isLogo,
  );
});

/// Keeps the lock-screen / notification metadata in step with now playing.
final metadataSyncProvider = Provider<void>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  ref.listen<NowPlaying>(nowPlayingProvider, (_, np) {
    handler.updateLiveMetadata(
      title: np.title,
      artist: np.artist,
      album: np.showName,
      artUri: np.artUrl == null ? null : Uri.tryParse(np.artUrl!),
    );
  }, fireImmediately: true);
});

/// Tracks seen during this session (LibreTime's public API only exposes the
/// previous track, so the "Last Played" list is built up on the device).
class RecentTracksNotifier extends Notifier<List<TrackInfo>> {
  static const _max = 20;

  @override
  List<TrackInfo> build() {
    ref.listen<AsyncValue<LiveInfo?>>(liveInfoProvider, (_, next) {
      final info = next.value;
      if (info != null) state = _merge(state, info);
    });
    final info = ref.read(liveInfoProvider).value;
    return info == null ? const [] : _merge(const [], info);
  }

  List<TrackInfo> _merge(List<TrackInfo> current, LiveInfo info) {
    final list = [...current];
    for (final t in [info.previous, info.current]) {
      if (t == null || t.title.isEmpty) continue;
      list.removeWhere((x) => x.key == t.key);
      list.insert(0, t);
    }
    return list.take(_max).toList();
  }
}

final recentTracksProvider = NotifierProvider<RecentTracksNotifier, List<TrackInfo>>(RecentTracksNotifier.new);

// ---------------------------------------------------------------------------
// Controller used by the UI
// ---------------------------------------------------------------------------
class AudioController {
  AudioController(this._ref);
  final Ref _ref;

  RadioAudioHandler get _h => _ref.read(audioHandlerProvider);

  bool get isLive => _h.source.value == PlaybackSource.live;
  bool get isPlaying => _h.playbackState.value.playing;

  Future<void> playLive() async {
    final cfg = _ref.read(configProvider).value;
    if (cfg == null) return;
    final url = cfg.streamUrl(dataSaver: _ref.read(settingsProvider).dataSaver);
    if (url == null) return;
    final np = _ref.read(nowPlayingProvider);
    await _h.playLive(
      url,
      MediaItem(
        id: url,
        title: np.title.isNotEmpty ? np.title : cfg.stationName,
        artist: np.artist,
        album: np.showName ?? cfg.stationName,
        artUri: np.artUrl == null ? null : Uri.tryParse(np.artUrl!),
        extras: const {'live': true},
      ),
    );
  }

  /// Hero button: start live, or play/pause it if already on live.
  Future<void> toggleLive() async {
    if (!isLive) return playLive();
    return isPlaying ? _h.pause() : _h.play();
  }

  Future<void> togglePlayPause() => isPlaying ? _h.pause() : _h.play();

  Future<void> stop() => _h.stop();

  Future<void> playPodcast(Podcast p) async {
    final cfg = _ref.read(configProvider).value;
    final art = assetUrl(p.coverArt, width: 600);
    await _h.playOnDemand(
      p.audioUrl,
      MediaItem(
        id: p.audioUrl,
        title: p.showTitle,
        artist: p.host,
        album: cfg?.stationName,
        artUri: art == null ? null : Uri.tryParse(art),
        duration: p.durationMinutes == null ? null : Duration(minutes: p.durationMinutes!),
      ),
    );
  }

  Future<void> seek(Duration d) => _h.seek(d);
  Future<void> skip(bool forward) => forward ? _h.fastForward() : _h.rewind();

  /// Re-opens the live stream at the newly selected quality.
  Future<void> applyQualityChange() async {
    if (isLive) {
      final wasPlaying = isPlaying;
      await playLive();
      if (!wasPlaying) await _h.pause();
    }
  }

  /// Pauses any audio for TV, SIP calls or video. Returns whether it was
  /// playing, to pass to [resume] afterwards.
  Future<bool> interrupt() async {
    final wasPlaying = isPlaying;
    if (wasPlaying) await _h.pause();
    return wasPlaying;
  }

  Future<void> resume(bool wasPlaying) async {
    if (wasPlaying) await _h.play();
  }
}

final audioControllerProvider = Provider<AudioController>((ref) => AudioController(ref));

// ---------------------------------------------------------------------------
// Sleep timer
// ---------------------------------------------------------------------------
class SleepTimerNotifier extends Notifier<DateTime?> {
  Timer? _timer;

  @override
  DateTime? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void start(Duration d) {
    _timer?.cancel();
    _timer = Timer(d, () {
      ref.read(audioHandlerProvider).stop();
      state = null;
    });
    state = DateTime.now().add(d);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    state = null;
  }
}

final sleepTimerProvider = NotifierProvider<SleepTimerNotifier, DateTime?>(SleepTimerNotifier.new);
