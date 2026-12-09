import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/router.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../providers/cms_providers.dart';

/// Content never stretches wider than this on tablets and desktop browsers.
const kMaxContentWidth = 900.0;

/// Centres [child] and caps its width so layouts stay tidy on wide screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = kMaxContentWidth});
  final Widget child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Network image with placeholder and error fallback.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.icon = Icons.radio_rounded, this.background});
  final String? url;
  final BoxFit fit;
  final IconData icon;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: background ?? AppColors.navyTint,
      alignment: Alignment.center,
      child: Icon(icon, color: AppColors.navy.withValues(alpha: 0.25), size: 32),
    );
    if (url == null || url!.isEmpty) return fallback;
    final img = CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, _) => Container(color: background ?? AppColors.navyTint),
      errorWidget: (_, _, _) => fallback,
    );
    return background == null ? img : ColoredBox(color: background!, child: img);
  }
}

/// Image for a Directus file id.
class CmsImage extends StatelessWidget {
  const CmsImage(this.fileId, {super.key, this.width = 800, this.fit = BoxFit.cover, this.icon = Icons.radio_rounded, this.background});
  final String? fileId;
  final int width;
  final BoxFit fit;
  final IconData icon;
  final Color? background;

  @override
  Widget build(BuildContext context) =>
      NetImage(assetUrl(fileId, width: width, fit: fit == BoxFit.contain ? 'contain' : 'cover'), fit: fit, icon: icon, background: background);
}

/// The station logo exactly as uploaded: shown whole, never cropped or tinted.
class StationLogo extends ConsumerWidget {
  const StationLogo({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(configProvider).value?.stationLogo;
    return SizedBox(
      width: size,
      height: size,
      child: logo == null
          ? Icon(Icons.radio_rounded, color: AppColors.orange, size: size * 0.8)
          : CmsImage(logo, width: (size * 3).round(), fit: BoxFit.contain, background: Colors.transparent),
    );
  }
}

/// Opens the shell drawer from any screen.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Menu',
        icon: const Icon(Icons.menu_rounded, color: AppColors.navy),
        onPressed: () => shellScaffoldKey.currentState?.openEndDrawer(),
      );
}

/// Branded AppBar for screens 2-8: logo, title, menu, and a thin orange
/// rule beneath, so every page carries the station identity.
PreferredSizeWidget screenAppBar(BuildContext context, String title, {List<Widget> actions = const [], PreferredSizeWidget? bottom}) {
  final bottomHeight = bottom?.preferredSize.height ?? 0;
  return AppBar(
    titleSpacing: 12,
    automaticallyImplyLeading: true,
    title: Row(children: [
      const StationLogo(size: 34),
      const SizedBox(width: 10),
      Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
    ]),
    actions: [...actions, const MenuButton()],
    bottom: PreferredSize(
      preferredSize: Size.fromHeight(bottomHeight + 3),
      child: Column(children: [
        ?bottom,
        Container(height: 3, decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.orange, AppColors.orangeSoft]))),
      ]),
    ),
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
        if (page.headerBanner != null) AspectRatio(aspectRatio: 3.2, child: CmsImage(page.headerBanner, width: 1200)),
        if (page.introText != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(page.introText!, style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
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
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator()));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.message = 'Something went wrong.', this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, size: 38, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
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
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 38, color: AppColors.navy.withValues(alpha: 0.25)),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
          ]),
        ),
      );
}

/// Section heading: navy title with a short orange underline, and an optional
/// action (e.g. "All news") on the same line.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(16, 18, 8, 8)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(text.toUpperCase(),
                  style: const TextStyle(fontSize: 14, letterSpacing: 1.1, fontWeight: FontWeight.w900, color: AppColors.navy)),
              const SizedBox(height: 4),
              Container(
                width: 36,
                height: 3,
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
              ),
            ]),
          ),
          ?trailing,
        ]),
      );
}

class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.label, {super.key, this.color, this.textColor});
  final String label;
  final Color? color;
  final Color? textColor;
  @override
  Widget build(BuildContext context) {
    final isBreaking = label == 'Breaking';
    final bg = color ?? (isBreaking ? AppColors.live : AppColors.orange);
    final fg = textColor ?? (isBreaking ? Colors.white : AppColors.navy);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
      child: Text(label.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.7, color: fg)),
    );
  }
}
