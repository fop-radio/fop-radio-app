import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../models/cms.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/common.dart';
import '../widgets/in_app_browser.dart';

/// Screen 8: About, sponsors, settings (stream quality, sleep timer) and the
/// extra in-app web tabs from `app_pages`.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final settings = ref.watch(settingsProvider);
    final pages = ref.watch(pagesProvider).value ?? const <AppPage>[];
    final about = pageByNumber(pages, 8);
    final webLinks = pages.where((p) => p.customWebviewUrl != null).toList();

    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 8, 'About & Settings')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        if (about?.headerBanner != null) AspectRatio(aspectRatio: 3.2, child: CmsImage(about!.headerBanner, width: 1200)),
        // Station
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            SizedBox(width: 64, height: 64, child: ClipRRect(borderRadius: BorderRadius.circular(14), child: NetImage(cfg?.logoUrl, fit: BoxFit.contain))),
            const SizedBox(width: 14),
            Expanded(child: Text(cfg?.stationName ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
          ]),
        ),
        if (about?.introText != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(about!.introText!, style: const TextStyle(color: Colors.white70, height: 1.5)),
          ),

        // Stream quality
        const SectionTitle('Stream quality'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, icon: Icon(Icons.high_quality_rounded), label: Text('High')),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.data_saver_on_rounded),
                label: const Text('Data saver'),
                enabled: cfg?.lowBitrateUrl != null,
              ),
            ],
            selected: {settings.dataSaver && cfg?.lowBitrateUrl != null},
            onSelectionChanged: (s) => ref.read(settingsProvider.notifier).setDataSaver(s.first),
          ),
        ),
        if (cfg?.lowBitrateUrl == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text('Data saver stream is not available.', style: TextStyle(fontSize: 12, color: Colors.white38)),
          ),

        // Sleep timer
        const SectionTitle('Sleep timer'),
        const _SleepTimer(),

        // Sponsors
        const SectionTitle('Our sponsors'),
        const AdvertCarousel(slot: 'home_row_4'),

        // Extra in-app web tabs
        if (webLinks.isNotEmpty) ...[
          const SectionTitle('More'),
          for (final p in webLinks)
            ListTile(
              leading: Icon(iconFor(p.iconName)),
              title: Text(p.menuTitle),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => InAppBrowser.open(context, p.customWebviewUrl, title: p.menuTitle),
            ),
        ],
      ]),
    );
  }
}

class _SleepTimer extends ConsumerStatefulWidget {
  const _SleepTimer();
  @override
  ConsumerState<_SleepTimer> createState() => _SleepTimerState();
}

class _SleepTimerState extends ConsumerState<_SleepTimer> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (ref.read(sleepTimerProvider) != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final endsAt = ref.watch(sleepTimerProvider);
    final n = ref.read(sleepTimerProvider.notifier);
    const options = [15, 30, 45, 60, 90];
    final remaining = endsAt?.difference(DateTime.now());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(label: const Text('Off'), selected: endsAt == null, onSelected: (_) => n.cancel()),
          for (final m in options) ActionChip(label: Text('$m min'), onPressed: () => n.start(Duration(minutes: m))),
        ]),
        if (remaining != null && !remaining.isNegative)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Radio stops in ${formatDuration(remaining)}', style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }
}
