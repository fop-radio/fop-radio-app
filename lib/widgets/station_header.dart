import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:marquee/marquee.dart';

import '../core/theme.dart';
import '../providers/cms_providers.dart';
import 'common.dart';

/// Home Row 1: [logo] [scrolling news ticker] [hamburger].
/// Ticker headlines are managed in the CMS under "News Ticker".
class StationHeader extends ConsumerWidget {
  const StationHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final ticker = ref.watch(tickerProvider).value ?? const [];
    final text = ticker.isEmpty ? (cfg?.stationName ?? '') : ticker.map((t) => t.text).join('     •     ');

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.orange, width: 3)),
      ),
      child: Row(children: [
        const StationLogo(size: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.navyTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                height: double.infinity,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.horizontal(left: Radius.circular(8)),
                ),
                child: const Text('NEWS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white)),
              ),
              Expanded(
                child: ClipRect(
                  child: text.isEmpty
                      ? const SizedBox.shrink()
                      : Marquee(
                          key: ValueKey(text),
                          text: text,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.navy),
                          velocity: 38,
                          blankSpace: 80,
                          startPadding: 12,
                          pauseAfterRound: Duration.zero,
                        ),
                ),
              ),
            ]),
          ),
        ),
        const MenuButton(),
      ]),
    );
  }
}
