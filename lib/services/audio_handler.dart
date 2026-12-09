import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

enum PlaybackSource { none, live, onDemand }

/// Shared audio engine for the live RSAS stream and podcast replays.
/// It runs as a background service (Android foreground service, iOS
/// background audio, Web Media Session) with lock-screen controls.
class RadioAudioHandler extends BaseAudioHandler with SeekHandler {
  RadioAudioHandler() {
    _player.playbackEventStream.map(_transformEvent).listen(playbackState.add, onError: (Object e, StackTrace st) {
      playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.error));
    });
    // ICY metadata from the RSAS stream (Android/iOS only; null on web).
    _player.icyMetadataStream.listen((m) {
      final t = m?.info?.title?.trim();
      if (t != null && t.isNotEmpty) icyTitle.add(t);
    });
    _player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed && source.value == PlaybackSource.onDemand) {
        stop();
      }
    });
  }

  final _player = AudioPlayer();

  final source = BehaviorSubject<PlaybackSource>.seeded(PlaybackSource.none);
  final icyTitle = BehaviorSubject<String?>.seeded(null);

  String? _liveUrl;
  String? _onDemandUrl;
  DateTime? _pausedAt;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  String? get currentLiveUrl => _liveUrl;
  String? get currentOnDemandUrl => _onDemandUrl;

  // ---- Live radio ----------------------------------------------------------
  Future<void> playLive(String url, MediaItem item) async {
    source.add(PlaybackSource.live);
    _liveUrl = url;
    _onDemandUrl = null;
    icyTitle.add(null);
    mediaItem.add(item);
    await _player.setAudioSource(AudioSource.uri(Uri.parse(url)), preload: true);
    await _player.play();
  }

  /// Updates the lock-screen / notification metadata for the live stream.
  void updateLiveMetadata({required String title, String? artist, String? album, Uri? artUri}) {
    final current = mediaItem.value;
    if (source.value != PlaybackSource.live || current == null) return;
    if (current.title == title && current.artist == artist && current.album == album && current.artUri == artUri) return;
    mediaItem.add(current.copyWith(title: title, artist: artist, album: album, artUri: artUri));
  }

  // ---- On-demand (podcasts) ------------------------------------------------
  Future<void> playOnDemand(String url, MediaItem item) async {
    source.add(PlaybackSource.onDemand);
    _onDemandUrl = url;
    _liveUrl = null;
    mediaItem.add(item);
    final duration = await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
    if (duration != null) mediaItem.add(item.copyWith(duration: duration));
    await _player.play();
  }

  // ---- Transport -----------------------------------------------------------
  @override
  Future<void> play() async {
    if (source.value == PlaybackSource.live && _liveUrl != null) {
      // A paused live stream goes stale. Reconnect to the live edge after 30 s.
      final pausedFor = _pausedAt == null ? Duration.zero : DateTime.now().difference(_pausedAt!);
      if (pausedFor > const Duration(seconds: 30) || _player.processingState == ProcessingState.idle) {
        await _player.setAudioSource(AudioSource.uri(Uri.parse(_liveUrl!)));
      }
    }
    _pausedAt = null;
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _pausedAt = DateTime.now();
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    source.add(PlaybackSource.none);
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> fastForward() => _skip(const Duration(seconds: 30));

  @override
  Future<void> rewind() => _skip(const Duration(seconds: -15));

  Future<void> _skip(Duration by) async {
    if (source.value != PlaybackSource.onDemand) return;
    final max = _player.duration ?? Duration.zero;
    var target = _player.position + by;
    if (target < Duration.zero) target = Duration.zero;
    if (max > Duration.zero && target > max) target = max;
    await _player.seek(target);
  }

  @override
  Future<void> onTaskRemoved() => stop();

  PlaybackState _transformEvent(PlaybackEvent event) {
    final isLive = source.value == PlaybackSource.live;
    final playing = _player.playing;
    return PlaybackState(
      controls: [
        if (!isLive) MediaControl.rewind,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.stop,
        if (!isLive) MediaControl.fastForward,
      ],
      systemActions: isLive
          ? const {}
          : const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: isLive ? const [0, 1] : const [0, 1, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }
}
