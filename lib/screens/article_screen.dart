import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../providers/cms_providers.dart';
import '../widgets/common.dart';
import '../widgets/in_app_browser.dart';

/// Native article reader. The shell's mini-player stays at the bottom.
class ArticleScreen extends ConsumerWidget {
  const ArticleScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(articleProvider(id));
    return Scaffold(
      body: async.when(
        loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
        error: (_, _) => Scaffold(
          appBar: AppBar(),
          body: ErrorView(message: 'This story is not available.', onRetry: () => ref.invalidate(articleProvider(id))),
        ),
        data: (a) => CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: a.featuredImage == null ? null : 260,
            actions: const [MenuButton()],
            flexibleSpace: a.featuredImage == null
                ? null
                : FlexibleSpaceBar(
                    background: Stack(fit: StackFit.expand, children: [
                      CmsImage(a.featuredImage, width: 1200),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x66000000), Color(0x00000000), Color(0x66000000)],
                          ),
                        ),
                      ),
                    ]),
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (a.category != null) CategoryBadge(a.category!),
                    const SizedBox(height: 10),
                    Text(a.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.2)),
                    if (a.subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(a.subtitle!, style: const TextStyle(fontSize: 17, color: AppColors.textSecondary, height: 1.35)),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      [if (a.author != null) 'By ${a.author}', formatDateTime(a.publishedAt)].where((s) => s.isNotEmpty).join('  ·  '),
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    const Divider(height: 32),
                    HtmlWidget(
                      a.body ?? '',
                      textStyle: const TextStyle(fontSize: 16.5, height: 1.6),
                      onTapUrl: (url) {
                        InAppBrowser.open(context, url);
                        return true;
                      },
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
