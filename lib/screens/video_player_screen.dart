import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/media.dart';
import '../providers/audio_providers.dart';
import '../providers/tv_provider.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';
import '../widgets/universal_video.dart';

/// Plays a YouTube or catch-up video. The radio pauses while you watch and
/// resumes when you leave this screen.
class VideoPlayerScreen extends ConsumerStatefulWidget {
  const VideoPlayerScreen({super.key, required this.item});
  final VideoItem? item;

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  late final AudioController _audio = ref.read(audioControllerProvider);
  YoutubePlayerController? _yt;
  bool _resumeAudio = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item?.kind == VideoKind.youtube) {
      _yt = YoutubePlayerController.fromVideoId(
        videoId: item!.id,
        autoPlay: true,
        params: const YoutubePlayerParams(showFullscreenButton: true),
      );
    }
    _pauseOtherMedia();
  }

  Future<void> _pauseOtherMedia() async {
    await ref.read(tvProvider.notifier).close();
    _resumeAudio = await _audio.interrupt();
  }

  @override
  void dispose() {
    _yt?.close();
    _audio.resume(_resumeAudio);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    if (item == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyView('This video is no longer available.'));
    }
    return Scaffold(
      appBar: AppBar(title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis), actions: const [MenuButton()]),
      body: ListView(children: [
        if (_yt != null)
          YoutubePlayer(controller: _yt!, aspectRatio: 16 / 9)
        else if (item.streamUrl != null)
          UniversalVideo(url: item.streamUrl!)
        else
          const AspectRatio(aspectRatio: 16 / 9, child: EmptyView('No stream URL.')),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(formatDate(item.publishedAt), style: const TextStyle(color: AppColors.textMuted)),
            if (item.description != null && item.description!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(item.description!, style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
            ],
          ]),
        ),
        const AdvertCarousel(slot: 'video_page'),
        const SizedBox(height: 24),
      ]),
    );
  }
}
