import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import 'common.dart';
import 'in_app_browser.dart';

/// Home: auto-scrolling strip of presenters (CMS collection "Presenters").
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
    // Gentle continuous scroll; pauses while the listener touches the strip.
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
      SizedBox(
        height: 132,
        child: Listener(
          onPointerDown: (_) => _userTouching = true,
          onPointerUp: (_) => _userTouching = false,
          onPointerCancel: (_) => _userTouching = false,
          child: ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: presenters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) => _PresenterChip(p: presenters[i]),
          ),
        ),
      ),
    ]);
  }
}

class _PresenterChip extends StatelessWidget {
  const _PresenterChip({required this.p});
  final Presenter p;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showPresenter(context, p),
      child: SizedBox(
        width: 92,
        child: Column(children: [
          Container(
            width: 80,
            height: 80,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [AppColors.orange, AppColors.navy], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: ClipOval(child: CmsImage(p.photo, width: 240, icon: Icons.person_rounded)),
          ),
          const SizedBox(height: 6),
          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
          if (p.showName != null)
            Text(p.showName!, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ]),
      ),
    );
  }

  static void _showPresenter(BuildContext context, Presenter p) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 110, height: 110, child: ClipOval(child: CmsImage(p.photo, width: 330, icon: Icons.person_rounded))),
            const SizedBox(height: 12),
            Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.navy)),
            if (p.showName != null) Text(p.showName!, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w700)),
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
    );
  }
}
