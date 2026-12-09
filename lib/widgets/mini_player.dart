import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/audio_providers.dart';
import '../services/audio_handler.dart';
import '../core/theme.dart';
import 'common.dart';

/// Persistent mini-player shown on every screen except Home (which has the
/// hero player). Covers both live radio and podcast replays.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(playbackSourceProvider).value ?? PlaybackSource.none;
    if (source == PlaybackSource.none) return const SizedBox.shrink();

    final item = ref.watch(mediaItemProvider).value;
    final pb = ref.watch(playbackStateProvider).value;
    final controller = ref.read(audioControllerProvider);
    final playing = pb?.playing ?? false;
    final busy = pb?.processingState == AudioProcessingState.loading || pb?.processingState == AudioProcessingState.buffering;
    final isLive = source == PlaybackSource.live;

    return Material(
      color: AppColors.surface,
      shape: const Border(top: BorderSide(color: AppColors.border)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!isLive) const _ProgressBar(),
        InkWell(
          onTap: () => context.go(isLive ? '/' : '/podcasts'),
          child: SizedBox(
            height: 60,
            child: Row(children: [
              const SizedBox(width: 10),
              SizedBox(
                width: 42,
                height: 42,
                child: ClipRRect(borderRadius: BorderRadius.circular(8), child: NetImage(item?.artUri?.toString())),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (isLive) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.live, borderRadius: BorderRadius.circular(3)),
                        child: const Text('LIVE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white)),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(item?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                    ),
                  ]),
                  Text(item?.artist ?? item?.album ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              if (!isLive)
                IconButton(tooltip: 'Back 15 seconds', icon: const Icon(Icons.replay_10_rounded, color: AppColors.navy), onPressed: () => controller.skip(false)),
              busy
                  ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton(
                      tooltip: playing ? 'Pause' : 'Play',
                      icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30, color: AppColors.navy),
                      onPressed: controller.togglePlayPause,
                    ),
              IconButton(tooltip: 'Stop', icon: const Icon(Icons.stop_rounded, color: AppColors.navy), onPressed: controller.stop),
              const SizedBox(width: 4),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ProgressBar extends ConsumerWidget {
  const _ProgressBar();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(mediaItemProvider).value?.duration;
    final v = (dur == null || dur.inMilliseconds == 0) ? 0.0 : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
    return LinearProgressIndicator(value: v, minHeight: 2);
  }
}
