import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../models/media.dart';
import '../providers/cms_providers.dart';
import '../providers/video_providers.dart';
import '../widgets/common.dart';

/// Screen 3: YouTube channel uploads plus CMS catch-up videos.
class VideosScreen extends ConsumerWidget {
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: screenAppBar(
          context,
          screenTitle(ref, 3, 'Watch'),
          bottom: const TabBar(tabs: [Tab(text: 'Channel'), Tab(text: 'Catch-Up')]),
        ),
        body: const TabBarView(children: [_YoutubeTab(), _CatchupTab()]),
      ),
    );
  }
}

class _YoutubeTab extends ConsumerWidget {
  const _YoutubeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(youtubeFeedProvider);
    final n = ref.read(youtubeFeedProvider.notifier);
    if (!s.configured) return const EmptyView('The station YouTube channel is not set up yet.', icon: Icons.smart_display_rounded);
    if (s.items.isEmpty && s.loading) return const LoadingView();
    if (s.items.isEmpty && s.error != null) return ErrorView(message: "Couldn't load the channel.", onRetry: n.loadMore);
    if (s.items.isEmpty) return const EmptyView('No videos yet.');

    return NotificationListener<ScrollNotification>(
      onNotification: (sn) {
        if (sn.metrics.extentAfter < 600) n.loadMore();
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: s.items.length + 1,
        itemBuilder: (context, i) {
          if (i == s.items.length) return s.loading ? const LoadingView() : const SizedBox(height: 16);
          return VideoCard(item: s.items[i]);
        },
      ),
    );
  }
}

class _CatchupTab extends ConsumerWidget {
  const _CatchupTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(catchupVideosProvider);
    final n = ref.read(catchupVideosProvider.notifier);
    if (s.isInitialLoading) return const LoadingView();
    if (s.items.isEmpty && s.error != null) return ErrorView(message: "Couldn't load catch-up videos.", onRetry: n.refresh);
    if (s.items.isEmpty) return const EmptyView('No catch-up videos yet.', icon: Icons.video_library_rounded);

    return RefreshIndicator(
      onRefresh: n.refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (sn) {
          if (sn.metrics.extentAfter < 600) n.loadMore();
          return false;
        },
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: s.items.length + 1,
          itemBuilder: (context, i) {
            if (i == s.items.length) return s.loading ? const LoadingView() : const SizedBox(height: 16);
            final CatchupVideo v = s.items[i];
            return VideoCard(
              item: VideoItem(
                kind: VideoKind.custom,
                id: '${v.id}',
                title: v.title,
                description: v.description,
                thumbnailUrl: assetUrl(v.thumbnail, width: 800),
                streamUrl: v.url,
                publishedAt: v.publishedAt,
              ),
              label: v.category,
            );
          },
        ),
      ),
    );
  }
}

class VideoCard extends StatelessWidget {
  const VideoCard({super.key, required this.item, this.label});
  final VideoItem item;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: () => context.push('/videos/play', extra: item),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              NetImage(item.thumbnailUrl, icon: Icons.smart_display_rounded),
              const Center(child: Icon(Icons.play_circle_fill_rounded, size: 56, color: Colors.white)),
              if (label != null) Positioned(left: 10, top: 10, child: CategoryBadge(label!)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(timeAgo(item.publishedAt), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
