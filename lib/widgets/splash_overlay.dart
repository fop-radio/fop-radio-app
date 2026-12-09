import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/cms.dart';
import 'common.dart';

/// Launch modal fed by `splash_notifications`: blurred backdrop, promo
/// image, badge, title, message, auto-dismiss countdown, "Enter App" and a
/// CTA that routes to `target_route`.
Future<void> showSplashOverlay(
  BuildContext context, {
  required SplashNotification notification,
  String? backdropUrl,
  required void Function(String route) onCta,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => _SplashOverlay(n: notification, backdropUrl: backdropUrl, onCta: onCta),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)), child: child),
    ),
  );
}

class _SplashOverlay extends StatefulWidget {
  const _SplashOverlay({required this.n, this.backdropUrl, required this.onCta});
  final SplashNotification n;
  final String? backdropUrl;
  final void Function(String route) onCta;

  @override
  State<_SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<_SplashOverlay> {
  late int _remaining = widget.n.autoDismissSeconds;
  Timer? _timer;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    if (_remaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_remaining <= 1) {
          _close();
        } else {
          setState(() => _remaining--);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _close([String? route]) {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    Navigator.of(context).pop();
    if (route != null) widget.onCta(route);
  }

  Color _badgeColor(BuildContext context) => switch (widget.n.type) {
        SplashType.breakingNews => AppColors.live,
        SplashType.upcomingShow => AppColors.orange,
        SplashType.specialEvent => AppColors.orangeSoft,
      };

  @override
  Widget build(BuildContext context) {
    final n = widget.n;
    final total = n.autoDismissSeconds;
    return Material(
      type: MaterialType.transparency,
      child: Stack(fit: StackFit.expand, children: [
        // Blurred station backdrop over the app
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Stack(fit: StackFit.expand, children: [
            if (widget.backdropUrl != null) Opacity(opacity: 0.35, child: NetImage(widget.backdropUrl)),
            const ColoredBox(color: Color(0xCC000E5B)),
          ]),
        ),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Countdown
                  if (total > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Stack(alignment: Alignment.center, children: [
                          CircularProgressIndicator(value: _remaining / total, strokeWidth: 3, color: Colors.white, backgroundColor: Colors.white24),
                          Text('$_remaining', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      color: AppColors.surface,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (n.bannerImage != null) AspectRatio(aspectRatio: 16 / 9, child: CmsImage(n.bannerImage, width: 1000)),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            CategoryBadge(n.badge, color: _badgeColor(context), textColor: n.type == SplashType.breakingNews ? Colors.white : AppColors.navy),
                            const SizedBox(height: 12),
                            Text(n.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15, color: AppColors.navy)),
                            if (n.message != null) ...[
                              const SizedBox(height: 10),
                              Text(n.message!, style: const TextStyle(fontSize: 15, color: AppColors.textSecondary, height: 1.4)),
                            ],
                            const SizedBox(height: 20),
                            Row(children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _close,
                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                  child: const Text('Enter App'),
                                ),
                              ),
                              if (n.targetRoute != null) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => _close(n.targetRoute),
                                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                    child: Text(n.ctaText ?? 'Open', maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ],
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
