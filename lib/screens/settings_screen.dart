import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../widgets/advert_carousel.dart';
import '../widgets/background_playback.dart';
import '../widgets/common.dart';
import '../widgets/in_app_browser.dart';

/// Google Font with a safe fallback if it can't be loaded.
TextStyle _font(String family, TextStyle base) {
  try {
    return GoogleFonts.getFont(family, textStyle: base);
  } catch (_) {
    return base;
  }
}

/// "89.7" -> "89.7 MHz"; labels that already have a unit are left alone.
String _withMhz(String label) {
  final t = label.trim();
  return RegExp(r'[A-Za-z]').hasMatch(t) ? t : '$t MHz';
}

/// Screen 8: About, stream quality, sleep timer, background playback,
/// sponsors (advert slot "sponsors") and the extra web links from app_pages.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final pages = ref.watch(pagesProvider).value ?? const <AppPage>[];
    final about = pageByNumber(pages, 8);
    final webLinks = pages.where((p) => p.customWebviewUrl != null).toList();
    final hasSponsors = (ref.watch(advertsProvider('sponsors')).value ?? const []).isNotEmpty;
    final title = screenTitle(ref, 8, 'About & Settings');

    return Scaffold(
      appBar: screenAppBar(context, title),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        if (about?.headerBanner != null) AspectRatio(aspectRatio: 3.2, child: CmsImage(about!.headerBanner, width: 1200)),
        ContentWidth(
          maxWidth: 680,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Station name and frequency in luxury display fonts (no logo
            // here: the logo is already in the page header).
            const SizedBox(height: 26),
            Text(
              cfg?.stationName ?? '',
              textAlign: TextAlign.center,
              style: _font('Bodoni Moda', const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: AppColors.navy, height: 1.1)),
            ),
            if (cfg?.frequencyLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                _withMhz(cfg!.frequencyLabel!),
                textAlign: TextAlign.center,
                style: _font('Italiana', const TextStyle(fontSize: 22, color: AppColors.orangeText, letterSpacing: 2.5)),
              ),
            ],
            if (about?.introText != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text(about!.introText!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.5)),
              ),

            // Stream quality
            const SectionTitle('Stream quality'),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('Choose the sound quality that suits your internet connection.',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            const _QualityPicker(),

            // Sleep timer
            const SectionTitle('Sleep timer'),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('Fall asleep to the radio. Playback stops by itself after the time you choose.',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            const _SleepTimer(),

            // Background playback help (Android)
            const SizedBox(height: 18),
            const BackgroundPlaybackTile(),

            // Sponsors
            if (hasSponsors) ...[
              const SectionTitle('Our sponsors'),
              const AdvertCarousel(slot: 'sponsors', aspectRatio: 3.2),
            ],

            // Extra in-app web tabs
            if (webLinks.isNotEmpty) ...[
              const SectionTitle('More'),
              for (final p in webLinks)
                ListTile(
                  leading: Icon(iconFor(p.iconName), color: AppColors.navy),
                  title: Text(p.menuTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textMuted),
                  onTap: () => InAppBrowser.open(context, p.customWebviewUrl, title: p.menuTitle),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _QualityPicker extends ConsumerWidget {
  const _QualityPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final dataSaver = ref.watch(settingsProvider).dataSaver;
    final hasLow = cfg?.lowBitrateUrl != null;
    final n = ref.read(settingsProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        Expanded(
          child: _OptionCard(
            icon: Icons.high_quality_rounded,
            title: 'High quality',
            subtitle: 'Best sound. For Wi-Fi or a strong 4G/5G signal. Uses about 85 MB per hour.',
            selected: !dataSaver || !hasLow,
            onTap: () => n.setDataSaver(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _OptionCard(
            icon: Icons.data_saver_on_rounded,
            title: 'Data saver',
            subtitle: hasLow
                ? 'Uses less mobile data, about 58 MB per hour. Best on weak or costly connections.'
                : 'Not available from this station yet.',
            selected: dataSaver && hasLow,
            onTap: hasLow ? () => n.setDataSaver(true) : null,
          ),
        ),
      ]),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.icon, required this.title, required this.subtitle, required this.selected, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: selected ? AppColors.orangeTint : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? AppColors.orange : AppColors.border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: selected ? AppColors.orangeText : AppColors.navy),
                const Spacer(),
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 20, color: selected ? AppColors.orangeText : AppColors.textMuted),
              ]),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.navy)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SleepTimer extends ConsumerStatefulWidget {
  const _SleepTimer();
  @override
  ConsumerState<_SleepTimer> createState() => _SleepTimerState();
}

class _SleepTimerState extends ConsumerState<_SleepTimer> {
  static String _label(int m) => switch (m) {
        < 60 => '$m min',
        60 => '1 hr',
        90 => '1½ hr',
        _ => '${m ~/ 60} hrs',
      };

  Timer? _tick;
  int? _chosen; // minutes last chosen, for highlighting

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
    const options = [15, 30, 45, 60, 90, 120];
    final remaining = endsAt?.difference(DateTime.now());
    final active = endsAt != null && remaining != null && !remaining.isNegative;

    Widget cell(String label, bool selected, VoidCallback onTap) => Material(
          color: selected ? AppColors.navy : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: selected ? AppColors.navy : AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Center(
              child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? Colors.white : AppColors.navy)),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.9,
          children: [
            cell('Off', !active, () {
              _chosen = null;
              n.cancel();
            }),
            for (final m in options)
              cell(_label(m), active && _chosen == m, () {
                setState(() => _chosen = m);
                n.start(Duration(minutes: m));
              }),
          ],
        ),
        if (active)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.orangeTint, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.bedtime_rounded, color: AppColors.orangeText),
              const SizedBox(width: 10),
              Expanded(
                child: Text('The radio will stop in ${formatDuration(remaining!)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
              ),
            ]),
          ),
      ]),
    );
  }
}
