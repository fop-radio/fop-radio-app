import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/media.dart';
import '../screens/app_shell.dart';
import '../screens/article_screen.dart';
import '../screens/cms_page_screen.dart';
import '../screens/events_screen.dart';
import '../screens/home_screen.dart';
import '../screens/news_hub_screen.dart';
import '../screens/podcasts_screen.dart';
import '../screens/schedule_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/studio_screen.dart';
import '../screens/tv_launch_screen.dart';
import '../screens/video_player_screen.dart';
import '../screens/videos_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final shellScaffoldKey = GlobalKey<ScaffoldState>(debugLabel: 'shell');

Page<void> _tab(Widget child) => NoTransitionPage<void>(child: child);

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    errorBuilder: (context, state) => const HomeScreen(),
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          // Screen 1
          GoRoute(path: '/', pageBuilder: (c, s) => _tab(const HomeScreen())),
          // Screen 2
          GoRoute(
            path: '/news',
            pageBuilder: (c, s) => _tab(const NewsHubScreen()),
            routes: [
              GoRoute(
                path: ':id',
                builder: (c, s) => ArticleScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
              ),
            ],
          ),
          // Screen 3
          GoRoute(
            path: '/videos',
            pageBuilder: (c, s) => _tab(const VideosScreen()),
            routes: [
              GoRoute(path: 'play', builder: (c, s) => VideoPlayerScreen(item: s.extra is VideoItem ? s.extra as VideoItem : null)),
            ],
          ),
          // Screens 4-8
          GoRoute(path: '/schedule', pageBuilder: (c, s) => _tab(const ScheduleScreen())),
          GoRoute(path: '/studio', pageBuilder: (c, s) => _tab(const StudioScreen())),
          GoRoute(path: '/podcasts', pageBuilder: (c, s) => _tab(const PodcastsScreen())),
          GoRoute(path: '/events', pageBuilder: (c, s) => _tab(const EventsScreen())),
          GoRoute(path: '/about', pageBuilder: (c, s) => _tab(const SettingsScreen())),
          // Extra CMS pages and deep links
          GoRoute(path: '/page/:slug', builder: (c, s) => CmsPageScreen(slug: s.pathParameters['slug'] ?? '')),
          GoRoute(path: '/tv', builder: (c, s) => const TvLaunchScreen()),
        ],
      ),
    ],
  );
});
