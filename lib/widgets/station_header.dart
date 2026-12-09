import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:marquee/marquee.dart';

import '../providers/cms_providers.dart';
import 'common.dart';

/// Home Row 1: [logo] [scrolling news ticker] [hamburger].
class StationHeader extends ConsumerWidget {
  const StationHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final ticker = ref.watch(tickerProvider).value ?? const [];
    final primary = Theme.of(context).colorScheme.primary;

    final text = ticker.isEmpty ? (cfg?.stationName ?? '') : ticker.map((t) => t.text).join('     •     ');

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFF0B0B0E),
      child: Row(children: [
        // Left: logo
        SizedBox(
          width: 44,
          height: 44,
          child: ClipRRect(borderRadius: BorderRadius.circular(10), child: NetImage(cfg?.logoUrl, fit: BoxFit.contain)),
        ),
        const SizedBox(width: 10),
        // Centre: ticker
        Expanded(
          child: Container(
            height: 32,
            decoration: BoxDecoration(color: const Color(0xFF17171C), borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                height: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: primary, borderRadius: const BorderRadius.horizontal(left: Radius.circular(8))),
                child: const Text('NEWS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
              ),
              Expanded(
                child: ClipRect(
                  child: text.isEmpty
                      ? const SizedBox.shrink()
                      : Marquee(
                          key: ValueKey(text),
                          text: text,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          velocity: 40,
                          blankSpace: 80,
                          startPadding: 12,
                          pauseAfterRound: Duration.zero,
                        ),
                ),
              ),
            ]),
          ),
        ),
        // Right: menu
        const MenuButton(),
      ]),
    );
  }
}
