import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/router.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../providers/tv_provider.dart';
import '../widgets/app_drawer.dart';
import '../widgets/in_app_browser.dart';
import '../widgets/mini_player.dart';
import '../widgets/splash_overlay.dart';
import '../widgets/tv_player.dart';

/// Persistent frame around every screen: TV dock (portrait) or full-screen TV
/// (landscape), drawer, mini-player and bottom navigation. It also owns the
/// launch splash and the "We're live on Radio TV" prompt.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static bool _splashHandled = false;
  bool _splashOpen = false;
  bool _tvPrompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSplash());
  }

  Future<void> _runSplash() async {
    if (_splashHandled) return;
    _splashHandled = true;
    try {
      final n = await ref.read(splashProvider.future).timeout(const Duration(seconds: 6));
      if (n != null && mounted) {
        final cfg = ref.read(configProvider).value;
        _splashOpen = true;
        await showSplashOverlay(
          context,
          notification: n,
          backdropUrl: assetUrl(cfg?.stationLogo, width: 800, fit: 'contain'),
          onCta: _openTarget,
        );
      }
    } catch (_) {
      // No splash if the CMS is unreachable; the app still opens.
    } finally {
      _splashOpen = false;
    }
    if (mounted && (ref.read(configProvider).value?.canShowTv ?? false)) _promptTv();
  }

  void _openTarget(String target) {
    if (target.startsWith('/tv')) {
      ref.read(tvProvider.notifier).open();
    } else if (target.startsWith('/')) {
      GoRouter.of(context).go(target);
    } else {
      InAppBrowser.open(context, target);
    }
  }

  void _promptTv() {
    if (_tvPrompted || _splashOpen || ref.read(tvProvider).open || !mounted) return;
    _tvPrompted = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 15),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.live_tv_rounded, color: AppColors.orangeSoft),
          SizedBox(width: 12),
          Expanded(child: Text("We're live on Radio TV. Switch from audio to TV?", style: TextStyle(color: Colors.white))),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            onPressed: messenger.hideCurrentSnackBar,
            child: const Text('Not now'),
          ),
          const SizedBox(width: 4),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange, foregroundColor: AppColors.navy),
            onPressed: () {
              messenger.hideCurrentSnackBar();
              ref.read(tvProvider.notifier).open();
            },
            child: const Text('Watch'),
          ),
        ]),
      ]),
    ));
  }

  int _navIndex(String loc) {
    if (loc == '/') return 0;
    if (loc.startsWith('/news')) return 1;
    if (loc.startsWith('/videos')) return 2;
    if (loc.startsWith('/studio')) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    // Prompt as soon as the CMS flips is_tv_live on.
    ref.listen<AsyncValue<AppConfig>>(configProvider, (prev, next) {
      final was = prev?.value?.canShowTv ?? false;
      final now = next.value?.canShowTv ?? false;
      if (now && !was) _promptTv();
      if (!now) _tvPrompted = false;
    });

    final tv = ref.watch(tvProvider);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final fullscreenTv = tv.open && (tv.fullscreen || (!kIsWeb && landscape));
    final dockTv = tv.open && !fullscreenTv;
    final isHome = widget.location == '/';
    // While the on-screen keyboard is open, hide the bottom bar and
    // mini-player so forms get the full screen.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: !fullscreenTv,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final n = ref.read(tvProvider.notifier);
        tv.fullscreen ? n.setFullscreen(false) : n.close();
      },
      child: Stack(children: [
        Scaffold(
          key: shellScaffoldKey,
          // Each screen's own Scaffold makes room for the keyboard; doing it
          // here as well reserved the space twice (a blank area over forms).
          resizeToAvoidBottomInset: false,
          endDrawer: AppDrawer(location: widget.location),
          body: Column(children: [
            if (dockTv) const TvDock(),
            Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: dockTv, child: widget.child),
            ),
          ]),
          bottomNavigationBar: keyboardOpen ? null : Column(mainAxisSize: MainAxisSize.min, children: [
            if (!isHome) const MiniPlayer(),
            NavigationBar(
              selectedIndex: _navIndex(widget.location),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) {
                switch (i) {
                  case 0:
                    context.go('/');
                  case 1:
                    context.go('/news');
                  case 2:
                    context.go('/videos');
                  case 3:
                    context.go('/studio');
                  default:
                    shellScaffoldKey.currentState?.openEndDrawer();
                }
              },
              destinations: const [
                NavigationDestination(icon: Icon(Icons.radio_outlined), selectedIcon: Icon(Icons.radio_rounded), label: 'Listen'),
                NavigationDestination(icon: Icon(Icons.newspaper_outlined), selectedIcon: Icon(Icons.newspaper_rounded), label: 'News'),
                NavigationDestination(icon: Icon(Icons.smart_display_outlined), selectedIcon: Icon(Icons.smart_display_rounded), label: 'Watch'),
                NavigationDestination(icon: Icon(Icons.mic_none_rounded), selectedIcon: Icon(Icons.mic_rounded), label: 'Studio'),
                NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'More'),
              ],
            ),
          ]),
        ),
        if (fullscreenTv) const Positioned.fill(child: TvFullscreen()),
      ]),
    );
  }
}
