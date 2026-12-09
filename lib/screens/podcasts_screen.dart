import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../models/cms.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../services/audio_handler.dart';
import '../widgets/common.dart';

/// Screen 6: show replays from `podcasts_catchup`, played through the shared
/// audio engine (background playback and lock-screen controls included).
class PodcastsScreen extends ConsumerWidget {
  const PodcastsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(podcastsProvider);
    final n = ref.read(podcastsProvider.notifier);

    Widget body;
    if (s.isInitialLoading) {
      body = const LoadingView();
    } else if (s.items.isEmpty && s.error != null) {
      body = ErrorView(message: "Couldn't load the podcasts.", onRetry: n.refresh);
    } else if (s.items.isEmpty) {
      body = const EmptyView('No replays yet.', icon: Icons.podcasts_rounded);
    } else {
      body = RefreshIndicator(
        onRefresh: n.refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (sn) {
            if (sn.metrics.extentAfter < 600) n.loadMore();
            return false;
          },
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: s.items.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) return const PageHeader(pageNumber: 6);
              if (i == s.items.length + 1) return s.loading ? const LoadingView() : const SizedBox(height: 16);
              return _PodcastTile(p: s.items[i - 1]);
            },
          ),
        ),
      );
    }

    return Scaffold(appBar: screenAppBar(context, screenTitle(ref, 6, 'Podcasts')), body: body);
  }
}

class _PodcastTile extends ConsumerWidget {
  const _PodcastTile({required this.p});
  final Podcast p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaItemProvider).value;
    final source = ref.watch(playbackSourceProvider).value;
    final playing = ref.watch(playbackStateProvider).value?.playing ?? false;
    final isCurrent = source == PlaybackSource.onDemand && item?.id == p.audioUrl;
    final controller = ref.read(audioControllerProvider);

    final meta = [
      if (p.host != null) p.host!,
      if (p.durationMinutes != null) '${p.durationMinutes} min',
      if (p.publishedAt != null) formatDate(p.publishedAt),
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(width: 64, height: 64, child: CmsImage(p.coverArt, width: 200, icon: Icons.podcasts_rounded)),
      ),
      title: Text(p.showTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: isCurrent ? Theme.of(context).colorScheme.primary : null)),
      subtitle: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: IconButton.filledTonal(
        tooltip: isCurrent && playing ? 'Pause' : 'Play',
        icon: Icon(isCurrent && playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        onPressed: () => isCurrent ? controller.togglePlayPause() : controller.playPodcast(p),
      ),
      onTap: () => isCurrent ? controller.togglePlayPause() : controller.playPodcast(p),
    );
  }
}
