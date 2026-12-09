import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import 'common.dart';
import 'in_app_browser.dart';

/// Auto-advancing banner carousel for an `advert_banners.placement_slot`.
/// Tapping opens `destination_url` in the in-app browser.
class AdvertCarousel extends ConsumerStatefulWidget {
  const AdvertCarousel({super.key, required this.slot, this.aspectRatio = 3.2, this.padding = const EdgeInsets.symmetric(horizontal: 16)});
  final String slot;
  final double aspectRatio;
  final EdgeInsets padding;

  @override
  ConsumerState<AdvertCarousel> createState() => _AdvertCarouselState();
}

class _AdvertCarouselState extends ConsumerState<AdvertCarousel> {
  final _page = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _startTimer(int count) {
    _timer?.cancel();
    if (count < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!_page.hasClients) return;
      final next = (_index + 1) % count;
      _page.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ads = ref.watch(advertsProvider(widget.slot)).value ?? const <Advert>[];
    if (ads.isEmpty) return const SizedBox.shrink();
    if (_timer == null) _startTimer(ads.length);

    return Padding(
      padding: widget.padding,
      child: Column(children: [
        AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: PageView.builder(
              controller: _page,
              itemCount: ads.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final ad = ads[i];
                return Semantics(
                  label: 'Advert: ${ad.title}',
                  button: ad.destinationUrl != null,
                  child: GestureDetector(
                    onTap: () => InAppBrowser.open(context, ad.destinationUrl, title: ad.title),
                    child: Stack(fit: StackFit.expand, children: [
                      CmsImage(ad.image, width: 1200),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                          child: const Text('AD', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
        if (ads.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < ads.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _index ? AppColors.orange : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}
