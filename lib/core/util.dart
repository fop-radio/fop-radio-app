import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'env.dart';

/// Directus asset URL with on-the-fly resizing.
String? assetUrl(String? fileId, {int? width, int? height, String fit = 'cover'}) {
  if (fileId == null || fileId.isEmpty) return null;
  final params = <String>[
    if (width != null) 'width=$width',
    if (height != null) 'height=$height',
    if (width != null || height != null) 'fit=$fit',
    'quality=80',
    'format=webp',
  ];
  return '${Env.cmsBaseUrl}/assets/$fileId?${params.join('&')}';
}

/// On the PWA, rewrites LibreTime and iTunes artwork URLs to go through the
/// CMS proxy (Caddy adds the CORS headers the browser needs). Unchanged on
/// Android and iOS.
String? webSafeUrl(String? url, {String? libretimeBase}) {
  if (!kIsWeb || url == null || url.isEmpty) return url;
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return url;
  // iTunes artwork CDN (is1..is5-ssl.mzstatic.com)
  if (RegExp(r'^is\d-ssl\.mzstatic\.com$').hasMatch(uri.host)) {
    return '${Env.webProxyBase}/artwork${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
  }
  final lt = libretimeBase == null ? null : Uri.tryParse(libretimeBase);
  if (lt != null && uri.host == lt.host) {
    return '${Env.webProxyBase}/libretime${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
  }
  return url;
}

Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.trim().replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(v);
}

DateTime? parseDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString();
  if (s.isEmpty) return null;
  // LibreTime sends "YYYY-MM-DD HH:MM:SS" (station-local); Directus sends ISO-8601.
  return DateTime.tryParse(s.contains('T') ? s : s.replaceFirst(' ', 'T'))?.toLocal();
}

final _dateFmt = DateFormat('d MMM yyyy');
final _dateTimeFmt = DateFormat('EEE d MMM, HH:mm');
final _timeFmt = DateFormat('HH:mm');

String formatDate(DateTime? d) => d == null ? '' : _dateFmt.format(d);
String formatDateTime(DateTime? d) => d == null ? '' : _dateTimeFmt.format(d);
String formatTime(DateTime? d) => d == null ? '' : _timeFmt.format(d);

String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return formatDate(d);
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Minimal HTML entity decoding for LibreTime strings.
String decodeEntities(String? s) {
  if (s == null) return '';
  return s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .trim();
}

/// Maps the CMS `icon_name` (Material icon names) to IconData.
IconData iconFor(String? name) {
  const icons = <String, IconData>{
    'home': Icons.home_rounded,
    'radio': Icons.radio_rounded,
    'newspaper': Icons.newspaper_rounded,
    'news': Icons.newspaper_rounded,
    'live_tv': Icons.live_tv_rounded,
    'tv': Icons.live_tv_rounded,
    'smart_display': Icons.smart_display_rounded,
    'video': Icons.smart_display_rounded,
    'play_circle': Icons.play_circle_rounded,
    'calendar_month': Icons.calendar_month_rounded,
    'schedule': Icons.schedule_rounded,
    'mic': Icons.mic_rounded,
    'call': Icons.call_rounded,
    'phone': Icons.phone_in_talk_rounded,
    'podcasts': Icons.podcasts_rounded,
    'headphones': Icons.headphones_rounded,
    'celebration': Icons.celebration_rounded,
    'event': Icons.event_rounded,
    'info': Icons.info_rounded,
    'settings': Icons.settings_rounded,
    'star': Icons.star_rounded,
    'favorite': Icons.favorite_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'language': Icons.language_rounded,
    'public': Icons.public_rounded,
    'music_note': Icons.music_note_rounded,
    'sports_soccer': Icons.sports_soccer_rounded,
    'mail': Icons.mail_rounded,
    'link': Icons.link_rounded,
  };
  return icons[name?.trim().toLowerCase()] ?? Icons.circle_outlined;
}
