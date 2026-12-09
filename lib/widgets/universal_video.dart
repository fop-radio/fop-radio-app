import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../providers/tv_provider.dart';
import '../services/web/hls_view.dart';

/// On-demand player for `catchup_videos` (MP4 or HLS). Uses Chewie on
/// Android/iOS, and on the web plays HLS through hls.js.
class UniversalVideo extends StatefulWidget {
  const UniversalVideo({super.key, required this.url});
  final String url;

  @override
  State<UniversalVideo> createState() => _UniversalVideoState();
}

class _UniversalVideoState extends State<UniversalVideo> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;

  bool get _webHls => kIsWeb && isHlsUrl(widget.url);

  @override
  void initState() {
    super.initState();
    if (!_webHls) _init();
  }

  Future<void> _init() async {
    final v = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _video = v;
    try {
      await v.initialize();
      if (!mounted) return;
      setState(() {
        _chewie = ChewieController(
          videoPlayerController: v,
          autoPlay: true,
          allowFullScreen: true,
          allowPlaybackSpeedChanging: false,
          aspectRatio: v.value.aspectRatio == 0 ? 16 / 9 : v.value.aspectRatio,
        );
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'This video could not be played.');
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    if (_webHls) disposeHlsView(widget.url);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (_webHls) {
      child = buildHlsView(widget.url, controls: true);
    } else if (_error != null) {
      child = Center(child: Text(_error!, style: const TextStyle(color: Colors.white70)));
    } else if (_chewie != null) {
      child = Chewie(controller: _chewie!);
    } else {
      child = const Center(child: CircularProgressIndicator());
    }
    return ColoredBox(color: Colors.black, child: AspectRatio(aspectRatio: 16 / 9, child: child));
  }
}
