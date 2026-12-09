import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/cms_providers.dart';
import '../widgets/common.dart';
import '../widgets/in_app_browser.dart';

/// Generic page for `app_pages` entries outside the fixed screens 1-8.
class CmsPageScreen extends ConsumerWidget {
  const CmsPageScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(pagesProvider);
    final page = pages.value?.where((p) => p.slug == slug).firstOrNull;

    if (pages.isLoading && page == null) return Scaffold(appBar: AppBar(), body: const LoadingView());
    if (page == null) return Scaffold(appBar: AppBar(), body: const EmptyView('Page not found.'));

    return Scaffold(
      appBar: screenAppBar(context, page.menuTitle),
      body: ListView(children: [
        if (page.headerBanner != null) AspectRatio(aspectRatio: 3.2, child: CmsImage(page.headerBanner, width: 1200)),
        if (page.introText != null)
          Padding(padding: const EdgeInsets.all(16), child: Text(page.introText!, style: const TextStyle(height: 1.5))),
        if (page.customWebviewUrl != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () => InAppBrowser.open(context, page.customWebviewUrl, title: page.menuTitle),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Open'),
            ),
          ),
      ]),
    );
  }
}
