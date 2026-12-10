import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';
import '../widgets/hero_player.dart';
import '../widgets/presenters_carousel.dart';
import '../widgets/station_header.dart';

/// Screen 1: Home / Live Radio.
///   Row 1  logo | news ticker | menu
///   Row 2  hero player (compact)
///   Row 3  top stories, 2 side by side (4 on wide screens)
///   Row 4  presenters carousel + a small advert
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Column(children: [
        const SafeArea(bottom: false, child: StationHeader()),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(featuredArticlesProvider);
              ref.invalidate(advertsProvider);
              ref.invalidate(presentersProvider);
              ref.invalidate(tickerProvider);
              await ref.read(featuredArticlesProvider.future).catchError((_) => <Article>[]);
            },
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const HeroPlayer(),
                // Its own slim row, separate from the hero and the articles.
                const _TopStoriesBar(),
                ContentWidth(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: 12),
                    const _FeaturedGrid(),
                    const PresentersCarousel(),
                    const SizedBox(height: 14),
                    const AdvertCarousel(slot: 'home_row_4', aspectRatio: 5),
                    const SizedBox(height: 20),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// Slim white bar holding "TOP STORIES" and "All news", on its own row
/// between the hero player and the article cards.
class _TopStoriesBar extends StatelessWidget {
  const _TopStoriesBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: ContentWidth(
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(children: [
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('TOP STORIES',
                    style: TextStyle(fontSize: 14, letterSpacing: 1.1, fontWeight: FontWeight.w900, color: AppColors.navy)),
                const SizedBox(height: 4),
                Container(width: 36, height: 3, decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2))),
              ]),
              const Spacer(),
              TextButton.icon(
                onPressed: () => context.go('/news'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                label: const Text('All news'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FeaturedGrid extends ConsumerWidget {
  const _FeaturedGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(featuredArticlesProvider);
    return async.when(
      loading: () => const SizedBox(height: 160, child: LoadingView()),
      error: (_, _) => ErrorView(message: "Couldn't load the news.", onRetry: () => ref.invalidate(featuredArticlesProvider)),
      data: (articles) {
        if (articles.isEmpty) return const EmptyView('No featured stories yet.', icon: Icons.newspaper_rounded);
        return LayoutBuilder(builder: (context, c) {
          // 2 across on phones, 3-4 on tablets and desktop.
          final cols = c.maxWidth >= 760 ? 4 : (c.maxWidth >= 560 ? 3 : 2);
          const gap = 12.0;
          final cardW = (c.maxWidth - 32 - gap * (cols - 1)) / cols;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final a in articles.take(cols == 3 ? 3 : 4)) SizedBox(width: cardW, child: _TeaserCard(article: a))],
            ),
          );
        });
      },
    );
  }
}

class _TeaserCard extends StatelessWidget {
  const _TeaserCard({required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push('/news/${article.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(fit: StackFit.expand, children: [
              CmsImage(article.featuredImage, width: 420, icon: Icons.newspaper_rounded),
              if (article.category != null) Positioned(left: 6, top: 6, child: CategoryBadge(article.category!)),
            ]),
          ),
          // Fixed-height title area (3 lines), so every card is the same size
          // however long or short the headline is. Respects the phone's text size.
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
            child: SizedBox(
              height: MediaQuery.textScalerOf(context).scale(13.5) * 1.25 * 3,
              width: double.infinity,
              child: Text(
                article.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.25, color: AppColors.textPrimary),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
