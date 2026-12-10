import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import 'common.dart';
import 'in_app_browser.dart';

/// Home: presenters (CMS collection "Presenters"), equally spaced for the
/// screen width. If they all fit, they sit in one evenly spaced row.
/// Otherwise the strip scrolls gently, with every slot the same width.
/// Tapping a presenter shows their bio and optional profile link.
class PresentersCarousel extends ConsumerStatefulWidget {
  const PresentersCarousel({super.key});
  @override
  ConsumerState<PresentersCarousel> createState() => _PresentersCarouselState();
}

class _PresentersCarouselState extends ConsumerState<PresentersCarousel> {
  final _scroll = ScrollController();
  Timer? _auto;
  bool _userTouching = false;

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!_scroll.hasClients || _userTouching) return;
      final max = _scroll.position.maxScrollExtent;
      if (max <= 0) return;
      final next = _scroll.offset + 0.6;
      _scroll.jumpTo(next >= max ? 0 : next);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final presenters = ref.watch(presentersProvider).value ?? const <Presenter>[];
    if (presenters.isEmpty) return const SizedBox.shrink();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Our presenters'),
      LayoutBuilder(builder: (context, c) {
        const hPad = 12.0;
        final avail = c.maxWidth - hPad * 2;
        // Photo grows a little on bigger screens: 72 on phones, up to 96.
        final photo = (avail / 5).clamp(72.0, 96.0);
        final minSlot = photo + 20; // photo + breathing room
        final perScreen = (avail / minSlot).floor().clamp(1, 12);
        final scaler = MediaQuery.textScalerOf(context);
        final height = photo + 8 + scaler.scale(12.5) * 1.3 + scaler.scale(11) * 1.3 + 8;

        if (presenters.length <= perScreen) {
          // Everyone fits: one row, equal space around each presenter.
          return SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: hPad),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [for (final p in presenters) SizedBox(width: minSlot, child: _PresenterChip(p: p, photo: photo))],
              ),
            ),
          );
        }

        // More than fit: equal-width slots so spacing stays even while scrolling.
        final slot = avail / perScreen;
        return SizedBox(
          height: height,
          child: Listener(
            onPointerDown: (_) => _userTouching = true,
            onPointerUp: (_) => _userTouching = false,
            onPointerCancel: (_) => _userTouching = false,
            child: ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: hPad),
              itemExtent: slot,
              itemCount: presenters.length,
              itemBuilder: (context, i) => Center(child: SizedBox(width: minSlot, child: _PresenterChip(p: presenters[i], photo: photo))),
            ),
          ),
        );
      }),
    ]);
  }
}

class _PresenterChip extends StatelessWidget {
  const _PresenterChip({required this.p, required this.photo});
  final Presenter p;
  final double photo;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showPresenter(context, p),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: photo,
          height: photo,
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [AppColors.orange, AppColors.navy], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: ClipOval(child: CmsImage(p.photo, width: (photo * 3).round(), icon: Icons.person_rounded)),
        ),
        const SizedBox(height: 6),
        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
        Text(p.showName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ]),
    );
  }

  static void _showPresenter(BuildContext context, Presenter p) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 110, height: 110, child: ClipOval(child: CmsImage(p.photo, width: 330, icon: Icons.person_rounded))),
              const SizedBox(height: 12),
              Text(p.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.navy)),
              if (p.showName != null)
                Text(p.showName!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w700)),
              if (p.bio != null) ...[
                const SizedBox(height: 12),
                Text(p.bio!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
              ],
              if (p.profileUrl != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    InAppBrowser.open(context, p.profileUrl, title: p.name);
                  },
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('More about this presenter'),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
