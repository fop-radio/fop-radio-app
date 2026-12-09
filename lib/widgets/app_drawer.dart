import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/router.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import 'common.dart';
import 'in_app_browser.dart';

/// Hamburger drawer: every visible `app_pages` entry. Pages with a
/// `custom_webview_url` open in the in-app browser sheet.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key, required this.location});
  final String location;

  static const _fallback = [
    AppPage(id: -1, pageNumber: 1, slug: 'home', menuTitle: 'Home', iconName: 'home'),
    AppPage(id: -2, pageNumber: 2, slug: 'news', menuTitle: 'News', iconName: 'newspaper'),
    AppPage(id: -3, pageNumber: 3, slug: 'videos', menuTitle: 'Watch', iconName: 'smart_display'),
    AppPage(id: -4, pageNumber: 4, slug: 'schedule', menuTitle: 'Schedule', iconName: 'calendar_month'),
    AppPage(id: -5, pageNumber: 5, slug: 'studio', menuTitle: 'Call the Studio', iconName: 'mic'),
    AppPage(id: -6, pageNumber: 6, slug: 'podcasts', menuTitle: 'Podcasts', iconName: 'podcasts'),
    AppPage(id: -7, pageNumber: 7, slug: 'events', menuTitle: 'Events', iconName: 'celebration'),
    AppPage(id: -8, pageNumber: 8, slug: 'about', menuTitle: 'About & Settings', iconName: 'info'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final pages = ref.watch(pagesProvider).value;
    final list = (pages == null || pages.isEmpty) ? _fallback : pages;

    return Drawer(
      backgroundColor: AppColors.surface,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const StationLogo(size: 56),
                const SizedBox(width: 12),
                Expanded(child: Text(cfg?.stationName ?? '', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.navy))),
              ]),
            ),
            Container(height: 3, color: AppColors.orange),
            for (final p in list)
              ListTile(
                leading: Icon(iconFor(p.iconName), color: AppColors.navy),
                title: Text(p.menuTitle, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                selectedTileColor: AppColors.orangeTint,
                selectedColor: AppColors.navy,
                trailing: p.customWebviewUrl != null ? const Icon(Icons.open_in_new_rounded, size: 18) : null,
                selected: p.route != null && p.route == location,
                onTap: () {
                  // Grab what we need before the drawer's context goes away.
                  final router = GoRouter.of(context);
                  final shellContext = shellScaffoldKey.currentContext;
                  Navigator.of(context).pop();
                  final route = p.route;
                  if (route != null) {
                    router.go(route);
                  } else if (shellContext != null && shellContext.mounted) {
                    InAppBrowser.open(shellContext, p.customWebviewUrl, title: p.menuTitle);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}
