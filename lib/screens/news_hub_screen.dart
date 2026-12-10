import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';

/// Screen 2: Newsroom. Desk tabs fit the screen width, and any that don't
/// fit go into a "More" menu. Loads 4 stories first, then more on scroll.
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
      if (_scroll.position.extentAfter < 500) ref.read(newsFeedProvider.notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(String c) {
    ref.read(newsFeedProvider.notifier).setCategory(c);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(newsFeedProvider);
    final notifier = ref.read(newsFeedProvider.notifier);

    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 2, 'Newsroom')),
      body: Column(children: [
        ContentWidth(child: _DeskTabs(selected: notifier.category, onSelect: _select)),
        const Divider(height: 1),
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
        // Always scrollable, so pull-to-refresh and "load more" work with 4 items.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        itemCount: feed.items.length + 1,
        separatorBuilder: (_, i) => (i + 1) % 8 == 0
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: AdvertCarousel(slot: 'news_feed', aspectRatio: 4))
            : const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, i) {
          if (i == feed.items.length) {
            if (feed.loading) return const LoadingView();
            if (feed.error != null) return Center(child: TextButton(onPressed: notifier.loadMore, child: const Text('Load more')));
            if (feed.hasMore) {
              return Center(child: TextButton(onPressed: notifier.loadMore, child: const Text('More stories')));
            }
            return const SizedBox(height: 8);
          }
          return ContentWidth(child: ArticleTile(article: feed.items[i]));
        },
      ),
    );
  }
}

/// Text tabs with an orange underline for the selected desk. Shows as many
/// as fit, and the rest go in a "More" dropdown.
class _DeskTabs extends StatelessWidget {
  const _DeskTabs({required this.selected, required this.onSelect});
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const tabW = 92.0;
      const moreW = 84.0;
      final all = newsCategories;
      var fit = ((c.maxWidth - 16) / tabW).floor();
      List<String> visible;
      List<String> overflow;
      if (fit >= all.length) {
        visible = all;
        overflow = const [];
      } else {
        fit = ((c.maxWidth - 16 - moreW) / tabW).floor().clamp(2, all.length);
        visible = all.take(fit).toList();
        overflow = all.skip(fit).toList();
        // Keep the selected desk visible by swapping it into the last slot.
        if (overflow.contains(selected)) {
          final last = visible.removeLast();
          visible.add(selected);
          overflow = [...overflow.where((x) => x != selected), last];
        }
      }

      return SizedBox(
        height: 48,
        child: Row(children: [
          const SizedBox(width: 8),
          for (final cat in visible) Expanded(child: _DeskTab(label: cat, selected: cat == selected, onTap: () => onSelect(cat))),
          if (overflow.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'More desks',
              onSelected: onSelect,
              itemBuilder: (_) => [for (final cat in overflow) PopupMenuItem(value: cat, child: Text(cat))],
              child: const SizedBox(
                width: moreW,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('More', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
                ]),
              ),
            ),
          const SizedBox(width: 8),
        ]),
      );
    });
  }
}

class _DeskTab extends StatelessWidget {
  const _DeskTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
              color: selected ? AppColors.navy : AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 3,
          width: selected ? 28 : 0,
          decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
        ),
      ]),
    );
  }
}

class ArticleTile extends StatelessWidget {
  const ArticleTile({super.key, required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final scaler = MediaQuery.textScalerOf(context);
    // Same thumbnail and same text-box height for every story, whatever the
    // headline length: badge line + 2 title lines + 1 subtitle line.
    final thumbW = w < 360 ? 100.0 : (w < 600 ? 116.0 : 140.0);
    final thumbH = thumbW * 0.72;
    final titleLine = scaler.scale(14.5) * 1.25;
    final textH = scaler.scale(11) * 1.6 + 6 + titleLine * 2 + 4 + scaler.scale(12) * 1.35 + 8; // +8 safety margin
    final rowH = textH > thumbH ? textH : thumbH;

    return InkWell(
      onTap: () => context.push('/news/${article.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: SizedBox(
          height: rowH,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: thumbW, height: thumbH, child: CmsImage(article.featuredImage, width: 320, icon: Icons.newspaper_rounded)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (article.category != null) ...[CategoryBadge(article.category!), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(timeAgo(article.publishedAt), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(article.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.25, color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(article.subtitle ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
