import 'dart:ui';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../providers/tv_provider.dart';
import '../services/audio_handler.dart';
import 'common.dart';

/// Home Row 2: full-bleed blurred album art, circular art with a centred
/// play/pause toggle, now-playing metadata and the TV / studio action pills.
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

    return SizedBox(
      height: 440,
      child: Stack(fit: StackFit.expand, children: [
        // Blurred, dimmed backdrop
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.clamp),
          child: NetImage(np.artUrl),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x99000000), Color(0xCC000000), Color(0xFF0B0B0E)],
            ),
          ),
        ),
        SafeArea(
          top: false,
          bottom: false,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            // Circular art + centred toggle
            Stack(alignment: Alignment.center, children: [
              Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 30, spreadRadius: 2)],
                  border: Border.all(color: Colors.white24, width: 3),
                ),
                child: ClipOval(child: NetImage(np.artUrl)),
              ),
              Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: controller.toggleLive,
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: buffering
                        ? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                        : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 52, color: Colors.white),
                  ),
                ),
              ),
              if (isLive)
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Stop',
                      icon: const Icon(Icons.stop_rounded, color: Colors.white),
                      onPressed: controller.stop,
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 20),
            // Metadata
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(children: [
                Text(np.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(np.artist, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, color: Colors.white70)),
                if (np.showName != null) ...[
                  const SizedBox(height: 8),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const _LiveDot(),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(np.showName!, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.secondary)),
                    ),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 18),
            // Action pills
            Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
              if ((cfg?.canShowTv ?? false) && !tvOpen)
                _PulsingPill(
                  icon: Icons.live_tv_rounded,
                  label: 'Switch to Radio TV',
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () => ref.read(tvProvider.notifier).open(),
                ),
              if (cfg?.isStudioLineOpen ?? false)
                _Pill(
                  icon: Icons.phone_in_talk_rounded,
                  label: 'Call Studio',
                  color: Theme.of(context).colorScheme.secondary,
                  onTap: () => context.go('/studio'),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
            ]),
          ),
        ),
      );
}

class _PulsingPill extends StatefulWidget {
  const _PulsingPill({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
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
            boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.25 + 0.45 * _c.value), blurRadius: 8 + 14 * _c.value, spreadRadius: 1 + 3 * _c.value)],
          ),
          child: Transform.scale(scale: 1 + 0.04 * _c.value, child: child),
        ),
        child: _Pill(icon: widget.icon, label: widget.label, color: widget.color, onTap: widget.onTap),
      );
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();
  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
      );
}
