import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../providers/tv_provider.dart';
import '../services/web/hls_view.dart';

/// The custom-skinned Radio TV surface. The shell places it either docked at
/// the top (portrait) or full screen (landscape / fullscreen button).
class TvSurface extends ConsumerStatefulWidget {
  const TvSurface({super.key, required this.fullscreen});
  final bool fullscreen;

  @override
  ConsumerState<TvSurface> createState() => _TvSurfaceState();
}

class _TvSurfaceState extends ConsumerState<TvSurface> {
  bool _controlsVisible = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(tvProvider);
    final n = ref.read(tvProvider.notifier);

    Widget video;
    if (tv.error != null) {
      video = Center(child: Text(tv.error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)));
    } else if (tv.usesWebHls) {
      video = buildHlsView(tv.url!, controls: false);
    } else if (tv.controller != null && tv.controller!.value.isInitialized) {
      video = Center(
        child: AspectRatio(aspectRatio: tv.controller!.value.aspectRatio, child: VideoPlayer(tv.controller!)),
      );
    } else {
      video = const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    return ColoredBox(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        video,
        // Tap layer (on web the <video> platform view swallows taps, so the
        // controls stay visible there).
        if (!kIsWeb) GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggleControls),
        AnimatedOpacity(
          opacity: (_controlsVisible || kIsWeb) ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: IgnorePointer(
            ignoring: !(_controlsVisible || kIsWeb),
            child: _Controls(fullscreen: widget.fullscreen, tv: tv, onAction: _scheduleHide, notifier: n),
          ),
        ),
      ]),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.fullscreen, required this.tv, required this.onAction, required this.notifier});
  final bool fullscreen;
  final TvState tv;
  final VoidCallback onAction;
  final TvNotifier notifier;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback onTap) => IconButton(
          tooltip: tip,
          color: Colors.white,
          icon: Icon(icon),
          onPressed: () {
            onTap();
            onAction();
          },
        );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xAA000000), Color(0x00000000), Color(0x00000000), Color(0xAA000000)],
          stops: [0, 0.3, 0.7, 1],
        ),
      ),
      child: Column(children: [
        Row(children: [
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
            child: const Text('● LIVE TV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
          const Spacer(),
          btn(Icons.close_rounded, 'Close TV and resume radio', notifier.close),
        ]),
        const Spacer(),
        Row(children: [
          btn(tv.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, tv.paused ? 'Play' : 'Pause', notifier.togglePause),
          btn(tv.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, tv.muted ? 'Unmute' : 'Mute', notifier.toggleMute),
          const Spacer(),
          btn(fullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, fullscreen ? 'Exit full screen' : 'Full screen',
              () => notifier.setFullscreen(!fullscreen)),
        ]),
      ]),
    );
  }
}

/// Full-screen TV layout: hides system bars while visible.
class TvFullscreen extends StatefulWidget {
  const TvFullscreen({super.key});
  @override
  State<TvFullscreen> createState() => _TvFullscreenState();
}

class _TvFullscreenState extends State<TvFullscreen> {
  @override
  void initState() {
    super.initState();
    if (!kIsWeb) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    if (!kIsWeb) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(backgroundColor: Colors.black, body: TvSurface(fullscreen: true));
}

/// Docked TV at the top of the shell in portrait (PiP-style).
class TvDock extends StatelessWidget {
  const TvDock({super.key});
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      color: Colors.black,
      padding: EdgeInsets.only(top: top),
      child: const AspectRatio(aspectRatio: 16 / 9, child: TvSurface(fullscreen: false)),
    );
  }
}
