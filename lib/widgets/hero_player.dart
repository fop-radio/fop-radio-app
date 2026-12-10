import 'dart:ui';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../providers/tv_provider.dart';
import '../services/audio_handler.dart';
import 'background_playback.dart';
import 'common.dart';

/// Home Row 2: blurred album-art backdrop, circular art with a centred
/// play/pause toggle, the frequency label, now-playing metadata and the
/// TV / studio action pills. Sized to leave room for the rest of the home
/// screen without much scrolling.
class HeroPlayer extends ConsumerWidget {
  const HeroPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final np = ref.watch(nowPlayingProvider);
    final cfg = ref.watch(configProvider).value;
    final pb = ref.watch(playbackStateProvider).value;
    final source = ref.watch(playbackSourceProvider).value ?? PlaybackSource.none;
    final tvOpen = ref.watch(tvProvider.select((s) => s.open));

    final isLive = source == PlaybackSource.live;
    final playing = isLive && (pb?.playing ?? false);
    final buffering = isLive &&
        (pb?.processingState == AudioProcessingState.loading || pb?.processingState == AudioProcessingState.buffering);
    final controller = ref.read(audioControllerProvider);

    // Smaller circle on short screens so rows 3-4 stay in view.
    final screenH = MediaQuery.sizeOf(context).height;
    final artSize = (screenH * 0.2).clamp(140.0, 190.0);

    Future<void> onToggle() async {
      if (!playing) await ensureBackgroundPlayback(context);
      await controller.toggleLive();
    }

    // ClipRect keeps the blur inside the hero, so its colours can't bleed
    // into the row below.
    return ClipRect(
      child: Stack(children: [
      // Blurred, dimmed backdrop
      Positioned.fill(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.clamp),
          child: NetImage(np.artUrl, fit: BoxFit.cover),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            // Neutral dark overlay (as in the first build) so the backdrop
            // takes on the colours of the album art / show logo.
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x59000000), Color(0x8C000000), Color(0xB3000000)],
            ),
          ),
        ),
      ),
      SizedBox(
        width: double.infinity,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
          // Circular art + frequency label + centred toggle
          SizedBox(
            width: artSize + 24,
            height: artSize + 24,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: artSize,
                height: artSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 24, spreadRadius: 1)],
                  border: Border.all(color: AppColors.orange, width: 3),
                ),
                // Album art and show logos fill the circle, so it is always a
                // clean round image of the same size.
                child: ClipOval(child: NetImage(np.artUrl, fit: BoxFit.cover, background: Colors.white)),
              ),
              Material(
                color: AppColors.navy.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onToggle,
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: buffering
                        ? const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                        : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 46, color: Colors.white),
                  ),
                ),
              ),
              if (cfg?.frequencyLabel != null)
                Positioned(top: 0, child: FrequencyLabel(text: cfg!.frequencyLabel!, colorHex: cfg.frequencyColorHex, font: cfg.frequencyFont)),
              if (isLive)
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: IconButton(
                      tooltip: 'Stop',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.stop_rounded, color: AppColors.navy),
                      onPressed: controller.stop,
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          // Metadata (centred)
          Text(np.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 2),
          Text(np.artist, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.85))),
          if (np.showName != null) ...[
            const SizedBox(height: 6),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.live, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(np.showName!, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.orangeSoft)),
              ),
            ]),
          ],
          const SizedBox(height: 12),
          // Action pills
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
            if ((cfg?.canShowTv ?? false) && !tvOpen)
              _PulsingPill(
                icon: Icons.live_tv_rounded,
                label: 'Switch to Radio TV',
                onTap: () => ref.read(tvProvider.notifier).open(),
              ),
            if (cfg?.isStudioLineOpen ?? false)
              _Pill(icon: Icons.phone_in_talk_rounded, label: 'Call Studio', onTap: () => context.go('/studio')),
          ]),
        ]),
        ),
      ),
    ]),
    );
  }
}

/// "89.7 FM" badge. Colour and font come from the CMS; Google Fonts are
/// fetched on first use and cached.
class FrequencyLabel extends StatelessWidget {
  const FrequencyLabel({super.key, required this.text, this.colorHex, this.font});
  final String text;
  final String? colorHex;
  final String? font;

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(colorHex) ?? AppColors.orangeSoft;
    const base = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 1.2, height: 1.1);
    TextStyle style;
    try {
      style = GoogleFonts.getFont(font ?? 'Cinzel', textStyle: base.copyWith(color: color));
    } catch (_) {
      style = base.copyWith(color: color);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 8)],
      ),
      child: Text(text, style: style),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.orange,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: AppColors.navy),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.navy)),
            ]),
          ),
        ),
      );
}

class _PulsingPill extends StatefulWidget {
  const _PulsingPill({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_PulsingPill> createState() => _PulsingPillState();
}

class _PulsingPillState extends State<_PulsingPill> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(color: AppColors.orange.withValues(alpha: 0.25 + 0.45 * _c.value), blurRadius: 8 + 14 * _c.value, spreadRadius: 1 + 3 * _c.value),
            ],
          ),
          child: Transform.scale(scale: 1 + 0.04 * _c.value, child: child),
        ),
        child: _Pill(icon: widget.icon, label: widget.label, onTap: widget.onTap),
      );
}
