import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/router.dart';
import '../core/util.dart';
import '../providers/cms_providers.dart';

/// Network image with placeholder and error fallback.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.icon = Icons.radio_rounded});
  final String? url;
  final BoxFit fit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: const Color(0xFF1E1E24),
      alignment: Alignment.center,
      child: Icon(icon, color: Colors.white24, size: 36),
    );
    if (url == null || url!.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, _) => Container(color: const Color(0xFF1E1E24)),
      errorWidget: (_, _, _) => fallback,
    );
  }
}

/// Image for a Directus file id.
class CmsImage extends StatelessWidget {
  const CmsImage(this.fileId, {super.key, this.width = 800, this.fit = BoxFit.cover, this.icon = Icons.radio_rounded});
  final String? fileId;
  final int width;
  final BoxFit fit;
  final IconData icon;

  @override
  Widget build(BuildContext context) => NetImage(assetUrl(fileId, width: width), fit: fit, icon: icon);
}

/// Opens the shell drawer from any screen.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () => shellScaffoldKey.currentState?.openEndDrawer(),
      );
}

/// Standard AppBar for screens 2-8.
PreferredSizeWidget screenAppBar(BuildContext context, String title, {List<Widget> actions = const [], PreferredSizeWidget? bottom}) {
  return AppBar(
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    actions: [...actions, const MenuButton()],
    bottom: bottom,
  );
}

/// Optional header banner and intro text from `app_pages` for a screen.
class PageHeader extends ConsumerWidget {
  const PageHeader({super.key, required this.pageNumber});
  final int pageNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = pageByNumber(ref.watch(pagesProvider).value, pageNumber);
    if (page == null || (page.headerBanner == null && page.introText == null)) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (page.headerBanner != null)
          AspectRatio(aspectRatio: 3.2, child: CmsImage(page.headerBanner, width: 1200)),
        if (page.introText != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(page.introText!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
          ),
      ],
    );
  }
}

String screenTitle(WidgetRef ref, int pageNumber, String fallback) =>
    pageByNumber(ref.watch(pagesProvider).value, pageNumber)?.menuTitle ?? fallback;

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.message = 'Something went wrong.', this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, size: 40, color: Colors.white38),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ],
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.message, {super.key, this.icon = Icons.inbox_rounded});
  final String message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: Colors.white24),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54)),
          ]),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w800, color: Colors.white70)),
          ),
          ?trailing,
        ]),
      );
}

class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.label, {super.key, this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? (label == 'Breaking' ? Colors.red : Theme.of(context).colorScheme.primary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
      child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white)),
    );
  }
}
