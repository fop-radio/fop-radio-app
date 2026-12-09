import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../widgets/common.dart';
import '../widgets/in_app_browser.dart';

/// Screen 7: events and giveaways, with ticket and entry links opening in
/// the in-app browser.
class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(eventsProvider);
    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 7, 'Events')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(eventsProvider.future),
        child: async.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(message: "Couldn't load events.", onRetry: () => ref.invalidate(eventsProvider)),
          data: (events) => ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const PageHeader(pageNumber: 7),
              if (events.isEmpty) const EmptyView('No upcoming events. Check back soon!', icon: Icons.celebration_rounded),
              for (final e in events) _EventCard(e: e),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.e});
  final EventPromo e;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: InkWell(
        onTap: () => _showDetails(context, e),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, height: 150, child: CmsImage(e.poster, width: 400, icon: Icons.celebration_rounded)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (e.eventDate != null)
                  Text(formatDateTime(e.eventDate).toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.secondary)),
                const SizedBox(height: 6),
                Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (e.location != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(Icons.place_rounded, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(child: Text(e.location!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                  ]),
                ],
                const SizedBox(height: 10),
                if (e.ticketUrl != null)
                  FilledButton.tonal(
                    onPressed: () => InAppBrowser.open(context, e.ticketUrl, title: e.title),
                    child: const Text('Tickets / Enter'),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  static void _showDetails(BuildContext context, EventPromo e) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (ctx, scroll) => ListView(controller: scroll, children: [
          if (e.poster != null) AspectRatio(aspectRatio: 4 / 3, child: CmsImage(e.poster, width: 1000, fit: BoxFit.cover)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text([formatDateTime(e.eventDate), if (e.location != null) e.location!].where((s) => s.isNotEmpty).join('  ·  '),
                  style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              if (e.description != null)
                HtmlWidget(e.description!, textStyle: const TextStyle(height: 1.5), onTapUrl: (url) {
                  InAppBrowser.open(ctx, url);
                  return true;
                }),
              const SizedBox(height: 20),
              if (e.ticketUrl != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => InAppBrowser.open(ctx, e.ticketUrl, title: e.title),
                    icon: const Icon(Icons.confirmation_number_rounded),
                    label: const Text('Get tickets / Enter'),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
