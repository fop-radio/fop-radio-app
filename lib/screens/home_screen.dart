import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';
import '../widgets/hero_player.dart';
import '../widgets/in_app_browser.dart';
import '../widgets/station_header.dart';

/// Screen 1: Home / Live Radio, in the strict 4-row layout.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Column(children: [
        // Row 1: logo | ticker | menu
        const SafeArea(bottom: false, child: StationHeader()),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(featuredArticlesProvider);
              ref.invalidate(advertsProvider);
              ref.invalidate(pagesProvider);
              ref.invalidate(tickerProvider);
              await ref.read(featuredArticlesProvider.future).catchError((_) => <Article>[]);
            },
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Row 2: hero audio player
                const HeroPlayer(),
                // Row 3: featured news teasers
                SectionTitle('Top stories', trailing: TextButton(onPressed: () => context.go('/news'), child: const Text('All news'))),
                const _FeaturedStrip(),
                // Row 4 top: advert carousel
                const SizedBox(height: 20),
                const AdvertCarousel(slot: 'home_row_4'),
                // Row 4 bottom: screen navigation
                const SectionTitle('Explore'),
                const _ScreenNav(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _FeaturedStrip extends ConsumerWidget {
  const _FeaturedStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(featuredArticlesProvider);
    return SizedBox(
      height: 210,
      child: async.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(message: "Couldn't load the news.", onRetry: () => ref.invalidate(featuredArticlesProvider)),
        data: (articles) {
          if (articles.isEmpty) return const EmptyView('No featured stories yet.', icon: Icons.newspaper_rounded);
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: articles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _TeaserCard(article: articles[i]),
          );
        },
      ),
    );
  }
}

class _TeaserCard extends StatelessWidget {
  const _TeaserCard({required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: () => context.push('/news/${article.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                CmsImage(article.featuredImage, width: 500, icon: Icons.newspaper_rounded),
                if (article.category != null) Positioned(left: 8, top: 8, child: CategoryBadge(article.category!)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Text(article.title, maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, height: 1.25)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ScreenNav extends ConsumerWidget {
  const _ScreenNav();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = (ref.watch(pagesProvider).value ?? const <AppPage>[]).where((p) => p.pageNumber != 1).toList();
    if (pages.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 110, mainAxisExtent: 92, crossAxisSpacing: 8, mainAxisSpacing: 8),
        itemCount: pages.length,
        itemBuilder: (context, i) {
          final p = pages[i];
          return Material(
            color: const Color(0xFF17171C),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                final route = p.route;
                if (route != null) {
                  context.go(route);
                } else {
                  InAppBrowser.open(context, p.customWebviewUrl, title: p.menuTitle);
                }
              },
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(iconFor(p.iconName), color: Theme.of(context).colorScheme.primary, size: 28),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(p.menuTitle, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
