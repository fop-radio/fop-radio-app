import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'providers/audio_providers.dart';
import 'providers/cms_providers.dart';

class RadioApp extends ConsumerWidget {
  const RadioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(metadataSyncProvider); // lock-screen metadata follows now playing
    ref.watch(recentTracksProvider); // start collecting "Last Played" immediately

    final router = ref.watch(routerProvider);
    final cfg = ref.watch(configProvider).value;

    return MaterialApp.router(
      title: cfg?.stationName ?? Env.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(cfg),
      darkTheme: buildTheme(cfg),
      themeMode: ThemeMode.dark,
      routerConfig: router,
    );
  }
}
