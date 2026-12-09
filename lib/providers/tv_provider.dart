import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../services/web/hls_view.dart';
import 'audio_providers.dart';
import 'cms_providers.dart';

bool isHlsUrl(String url) => url.toLowerCase().contains('.m3u8');

class TvState {
  final bool open;
  final String? url;
  final VideoPlayerController? controller; // null on web+HLS (hls.js view instead)
  final bool initializing;
  final bool fullscreen;
  final bool muted;
  final bool paused;
  final String? error;
  final bool resumeAudioOnClose;

  const TvState({
    this.open = false,
    this.url,
    this.controller,
    this.initializing = false,
    this.fullscreen = false,
    this.muted = false,
    this.paused = false,
    this.error,
    this.resumeAudioOnClose = false,
  });

  bool get usesWebHls => kIsWeb && url != null && isHlsUrl(url!);

  TvState copyWith({bool? initializing, bool? fullscreen, bool? muted, bool? paused, String? error}) => TvState(
        open: open,
        url: url,
        controller: controller,
        initializing: initializing ?? this.initializing,
        fullscreen: fullscreen ?? this.fullscreen,
        muted: muted ?? this.muted,
        paused: paused ?? this.paused,
        error: error ?? this.error,
        resumeAudioOnClose: resumeAudioOnClose,
      );
}

/// Radio TV overlay. Opening pauses the RSAS audio; closing resumes it if it
/// was playing. The video controller lives here, not in a widget, so the
/// stream keeps playing while the layout switches between docked (portrait)
/// and full screen (landscape).
class TvNotifier extends Notifier<TvState> {
  @override
  TvState build() {
    ref.onDispose(() => state.controller?.dispose());
    return const TvState();
  }

  Future<void> open() async {
    if (state.open) return;
    final url = ref.read(configProvider).value?.radioTvStreamUrl;
    if (url == null) return;

    final resume = await ref.read(audioControllerProvider).interrupt();

    if (kIsWeb && isHlsUrl(url)) {
      state = TvState(open: true, url: url, resumeAudioOnClose: resume);
      return;
    }

    final c = VideoPlayerController.networkUrl(
      Uri.parse(url),
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: false),
    );
    state = TvState(open: true, url: url, controller: c, initializing: true, resumeAudioOnClose: resume);
    try {
      await c.initialize();
      if (state.controller != c) return; // closed while loading
      await c.play();
      state = state.copyWith(initializing: false);
    } catch (_) {
      if (state.controller != c) return;
      state = state.copyWith(initializing: false, error: 'The Radio TV stream is not available right now.');
    }
  }

  Future<void> close() async {
    if (!state.open) return;
    final s = state;
    state = const TvState();
    await _setOrientationLock(false);
    if (s.usesWebHls) {
      disposeHlsView(s.url!);
    } else {
      await s.controller?.pause();
      await s.controller?.dispose();
    }
    await ref.read(audioControllerProvider).resume(s.resumeAudioOnClose);
  }

  void toggleMute() {
    final muted = !state.muted;
    if (state.usesWebHls) {
      setHlsMuted(state.url!, muted);
    } else {
      state.controller?.setVolume(muted ? 0 : 1);
    }
    state = state.copyWith(muted: muted);
  }

  void togglePause() {
    final paused = !state.paused;
    if (state.usesWebHls) {
      setHlsPlaying(state.url!, !paused);
    } else {
      paused ? state.controller?.pause() : state.controller?.play();
    }
    state = state.copyWith(paused: paused);
  }

  /// Fullscreen button: locks landscape on phones. On web it switches the
  /// layout to full screen.
  Future<void> setFullscreen(bool on) async {
    state = state.copyWith(fullscreen: on);
    await _setOrientationLock(on);
  }

  Future<void> _setOrientationLock(bool landscape) async {
    if (kIsWeb) return;
    await SystemChrome.setPreferredOrientations(
      landscape ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : DeviceOrientation.values,
    );
  }
}

final tvProvider = NotifierProvider<TvNotifier, TvState>(TvNotifier.new);
