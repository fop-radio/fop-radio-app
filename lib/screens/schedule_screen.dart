import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/media.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../widgets/common.dart';

/// Screen 4: On Air, Up Next, Last Played and a 7-day schedule from LibreTime.
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});
  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 7, vsync: this)..addListener(() => setState(() {}));
  bool _showAllPlayed = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(configProvider).value;
    final title = screenTitle(ref, 4, 'Schedule');

    if (cfg != null && cfg.libretimeApiBaseUrl == null) {
      return Scaffold(appBar: screenAppBar(context, title), body: const EmptyView('The programme schedule is not connected yet.', icon: Icons.calendar_month_rounded));
    }

    final live = ref.watch(liveInfoProvider).value;
    final played = ref.watch(recentTracksProvider).where((t) => t.key != live?.current?.key).toList();
    final week = ref.watch(scheduleProvider);
    final days = week.value ?? const [];
    final dayIndex = _tabs.index.clamp(0, days.isEmpty ? 0 : days.length - 1);
    final dayShows = days.isEmpty ? const <ShowInfo>[] : days[dayIndex].$2;

    return Scaffold(
      appBar: screenAppBar(context, title),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(scheduleProvider);
          ref.invalidate(liveInfoProvider);
        },
        child: CustomScrollView(slivers: [
          const SliverToBoxAdapter(child: PageHeader(pageNumber: 4)),
          // On air
          SliverToBoxAdapter(child: _OnAirCard(live: live)),
          // Up next
          if (live?.next != null || (live?.nextShows.isNotEmpty ?? false)) ...[
            const SliverToBoxAdapter(child: SectionTitle('Up next')),
            if (live?.next != null)
              SliverToBoxAdapter(
                child: ListTile(
                  leading: const Icon(Icons.queue_music_rounded),
                  title: Text(live!.next!.title),
                  subtitle: Text(live.next!.artist),
                  trailing: Text(formatTime(live.next!.starts), style: const TextStyle(color: AppColors.textMuted)),
                ),
              ),
            if (live?.nextShows.isNotEmpty ?? false)
              SliverToBoxAdapter(child: _ShowTile(show: live!.nextShows.first, label: 'Next show')),
          ],
          // Last played
          if (played.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: SectionTitle('Last played',
                  trailing: played.length > 5
                      ? TextButton(
                          onPressed: () => setState(() => _showAllPlayed = !_showAllPlayed),
                          child: Text(_showAllPlayed ? 'Show less' : 'Show all'),
                        )
                      : null),
            ),
            SliverList.builder(
              itemCount: _showAllPlayed ? played.length : played.length.clamp(0, 5),
              itemBuilder: (context, i) {
                final t = played[i];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.history_rounded, color: AppColors.textMuted),
                  title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(formatTime(t.starts), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                );
              },
            ),
          ],
          // Weekly schedule
          const SliverToBoxAdapter(child: SectionTitle('This week')),
          SliverToBoxAdapter(
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (var i = 0; i < 7; i++)
                  Tab(text: i == 0 ? 'Today' : DateFormat('EEE d').format(DateTime.now().add(Duration(days: i)))),
              ],
            ),
          ),
          if (week.isLoading && days.isEmpty)
            const SliverToBoxAdapter(child: LoadingView())
          else if (week.hasError && days.isEmpty)
            SliverToBoxAdapter(child: ErrorView(message: "Couldn't load the schedule.", onRetry: () => ref.invalidate(scheduleProvider)))
          else if (dayShows.isEmpty)
            const SliverToBoxAdapter(child: EmptyView('Nothing scheduled.', icon: Icons.event_busy_rounded))
          else
            SliverList.builder(itemCount: dayShows.length, itemBuilder: (context, i) => _ShowTile(show: dayShows[i])),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]),
      ),
    );
  }
}

class _OnAirCard extends StatelessWidget {
  const _OnAirCard({required this.live});
  final LiveInfo? live;

  @override
  Widget build(BuildContext context) {
    final show = live?.currentShow;
    final track = live?.current;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 88, height: 88, child: NetImage(show?.imageUrl, icon: Icons.mic_external_on_rounded)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const CategoryBadge('On air', color: AppColors.live, textColor: Colors.white),
              const SizedBox(height: 8),
              Text(show?.name ?? 'Non-stop music', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              if (show?.starts != null)
                Text('${formatTime(show!.starts)} – ${formatTime(show.ends)}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              if (track != null) ...[
                const SizedBox(height: 6),
                Text('♪ ${track.display}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ShowTile extends StatelessWidget {
  const _ShowTile({required this.show, this.label});
  final ShowInfo show;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final onAir = show.isOnAirNow;
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 48, height: 48, child: NetImage(show.imageUrl, icon: Icons.mic_rounded)),
      ),
      title: Text(show.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: onAir ? FontWeight.w800 : FontWeight.w600)),
      subtitle: Text(
        [if (label != null) label!, '${formatTime(show.starts)} – ${formatTime(show.ends)}'].join(' · '),
        style: const TextStyle(fontSize: 12),
      ),
      trailing: onAir ? const CategoryBadge('Live', color: AppColors.live, textColor: Colors.white) : null,
    );
  }
}
