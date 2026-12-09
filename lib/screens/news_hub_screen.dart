import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';

/// Screen 2: Superdesk-style news hub with desk chips and infinite scroll.
class NewsHubScreen extends ConsumerStatefulWidget {
  const NewsHubScreen({super.key});
  @override
  ConsumerState<NewsHubScreen> createState() => _NewsHubScreenState();
}

class _NewsHubScreenState extends ConsumerState<NewsHubScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) ref.read(newsFeedProvider.notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(newsFeedProvider);
    final notifier = ref.read(newsFeedProvider.notifier);

    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 2, 'Newsroom')),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: newsCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final c = newsCategories[i];
              return ChoiceChip(
                label: Text(c),
                selected: notifier.category == c,
                onSelected: (_) {
                  notifier.setCategory(c);
                  if (_scroll.hasClients) _scroll.jumpTo(0);
                },
              );
            },
          ),
        ),
        Expanded(child: _buildList(feed, notifier)),
      ]),
    );
  }

  Widget _buildList(PagedState<Article> feed, NewsFeedNotifier notifier) {
    if (feed.isInitialLoading) return const LoadingView();
    if (feed.items.isEmpty && feed.error != null) {
      return ErrorView(message: "Couldn't load the newsroom.", onRetry: notifier.refresh);
    }
    if (feed.items.isEmpty) return const EmptyView('No stories in this desk yet.', icon: Icons.newspaper_rounded);

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        itemCount: feed.items.length + 1,
        separatorBuilder: (_, i) => (i + 1) % 8 == 0
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: AdvertCarousel(slot: 'news_feed', aspectRatio: 4))
            : const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, i) {
          if (i == feed.items.length) {
            if (feed.loading) return const LoadingView();
            if (feed.error != null) return TextButton(onPressed: notifier.loadMore, child: const Text('Load more'));
            return feed.hasMore ? const SizedBox(height: 40) : const SizedBox(height: 8);
          }
          return ArticleTile(article: feed.items[i]);
        },
      ),
    );
  }
}

class ArticleTile extends StatelessWidget {
  const ArticleTile({super.key, required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/news/${article.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(width: 112, height: 76, child: CmsImage(article.featuredImage, width: 300, icon: Icons.newspaper_rounded)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (article.category != null) ...[CategoryBadge(article.category!), const SizedBox(width: 8)],
                Text(timeAgo(article.publishedAt), style: const TextStyle(fontSize: 11, color: Colors.white54)),
              ]),
              const SizedBox(height: 6),
              Text(article.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.25)),
              if (article.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(article.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white60)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
