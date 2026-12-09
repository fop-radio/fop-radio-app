import '../core/env.dart';
import '../core/util.dart';

String? _s(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

bool _b(dynamic v) => v == true || v == 1 || v == 'true';
int? _i(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

/// File fields may come back as a UUID string or (if expanded) an object.
String? _file(dynamic v) => v is Map ? _s(v['id']) : _s(v);

class AppConfig {
  final String stationName;
  final String? stationLogo;
  final String? frequencyLabel;
  final String? frequencyColorHex;
  final String? frequencyFont;
  final String? primaryColorHex;
  final String? accentColorHex;
  final String? audioStreamUrl;
  final String? lowBitrateUrl;
  final String? libretimeApiBaseUrl;
  final bool isTvLive;
  final String? radioTvStreamUrl;
  final String? youtubeChannelId;
  final String? youtubeApiKey;
  final bool isStudioLineOpen;
  final String? sipWssServer;
  final String? sipDomain;
  final String? studioSipExtension;
  final String? listenerSipUsername;
  final String? listenerSipAuthUser;
  final String? listenerSipPassword;
  final String? stunServerUrl;

  const AppConfig({
    required this.stationName,
    this.stationLogo,
    this.frequencyLabel,
    this.frequencyColorHex,
    this.frequencyFont,
    this.primaryColorHex,
    this.accentColorHex,
    this.audioStreamUrl,
    this.lowBitrateUrl,
    this.libretimeApiBaseUrl,
    this.isTvLive = false,
    this.radioTvStreamUrl,
    this.youtubeChannelId,
    this.youtubeApiKey,
    this.isStudioLineOpen = false,
    this.sipWssServer,
    this.sipDomain,
    this.studioSipExtension,
    this.listenerSipUsername,
    this.listenerSipAuthUser,
    this.listenerSipPassword,
    this.stunServerUrl,
  });

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        stationName: _s(j['station_name']) ?? Env.appName,
        stationLogo: _file(j['station_logo']),
        frequencyLabel: _s(j['frequency_label']),
        frequencyColorHex: _s(j['frequency_color_hex']),
        frequencyFont: _s(j['frequency_font']),
        primaryColorHex: _s(j['primary_color_hex']),
        accentColorHex: _s(j['accent_color_hex']),
        audioStreamUrl: _s(j['rsas_audio_stream_url']),
        lowBitrateUrl: _s(j['rsas_low_bitrate_url']),
        libretimeApiBaseUrl: _s(j['libretime_api_base_url']),
        isTvLive: _b(j['is_tv_live']),
        radioTvStreamUrl: _s(j['radio_tv_stream_url']),
        youtubeChannelId: _s(j['youtube_channel_id']),
        youtubeApiKey: _s(j['youtube_api_key']),
        isStudioLineOpen: _b(j['is_studio_line_open']),
        sipWssServer: _s(j['sip_wss_server']),
        sipDomain: _s(j['sip_domain']),
        studioSipExtension: _s(j['studio_sip_extension']),
        listenerSipUsername: _s(j['listener_sip_username']),
        listenerSipAuthUser: _s(j['listener_sip_auth_user']),
        listenerSipPassword: _s(j['listener_sip_password']),
        stunServerUrl: _s(j['stun_server_url']),
      );

  String? get logoUrl => assetUrl(stationLogo, width: 256, fit: 'contain');

  bool get canShowTv => isTvLive && radioTvStreamUrl != null;

  bool get sipConfigured =>
      sipWssServer != null &&
      sipDomain != null &&
      studioSipExtension != null &&
      listenerSipUsername != null &&
      listenerSipPassword != null;

  /// Picks the stream for the user's quality preference.
  String? streamUrl({required bool dataSaver}) =>
      dataSaver && lowBitrateUrl != null ? lowBitrateUrl : audioStreamUrl;
}

enum SplashType { breakingNews, upcomingShow, specialEvent }

class SplashNotification {
  final int id;
  final SplashType type;
  final String title;
  final String? message;
  final String? bannerImage;
  final String? ctaText;
  final String? targetRoute;
  final int autoDismissSeconds;

  const SplashNotification({
    required this.id,
    required this.type,
    required this.title,
    this.message,
    this.bannerImage,
    this.ctaText,
    this.targetRoute,
    this.autoDismissSeconds = 6,
  });

  factory SplashNotification.fromJson(Map<String, dynamic> j) => SplashNotification(
        id: _i(j['id']) ?? 0,
        type: switch (j['notification_type']) {
          'upcoming_show' => SplashType.upcomingShow,
          'special_event' => SplashType.specialEvent,
          _ => SplashType.breakingNews,
        },
        title: _s(j['title']) ?? '',
        message: _s(j['message']),
        bannerImage: _file(j['banner_image']),
        ctaText: _s(j['cta_button_text']),
        targetRoute: _s(j['target_route']),
        autoDismissSeconds: (_i(j['auto_dismiss_seconds']) ?? 6).clamp(0, 120),
      );

  String get badge => switch (type) {
        SplashType.breakingNews => 'Breaking News',
        SplashType.upcomingShow => 'Upcoming Show',
        SplashType.specialEvent => 'Special Event',
      };
}

class TickerItem {
  final int id;
  final String text;
  const TickerItem(this.id, this.text);
  factory TickerItem.fromJson(Map<String, dynamic> j) => TickerItem(_i(j['id']) ?? 0, _s(j['headline_text']) ?? '');
}

/// Desk filter on the News page. "Breaking" stories appear under "All" and in
/// the home page's top stories, so it isn't offered as its own tab.
const newsCategories = ['All', 'Local', 'National', 'Music', 'Sport', 'Entertainment'];

class Article {
  final int id;
  final String title;
  final String? subtitle;
  final String? category;
  final String? author;
  final String? featuredImage;
  final String? body;
  final DateTime? publishedAt;

  const Article({
    required this.id,
    required this.title,
    this.subtitle,
    this.category,
    this.author,
    this.featuredImage,
    this.body,
    this.publishedAt,
  });

  factory Article.fromJson(Map<String, dynamic> j) => Article(
        id: _i(j['id']) ?? 0,
        title: _s(j['title']) ?? '',
        subtitle: _s(j['subtitle']),
        category: _s(j['desk_category']),
        author: _s(j['author_name']),
        featuredImage: _file(j['featured_image']),
        body: _s(j['body_content']),
        publishedAt: parseDate(j['published_at']),
      );
}

class PagedResult<T> {
  final List<T> items;
  final int total;
  const PagedResult(this.items, this.total);
}

class Advert {
  final int id;
  final String title;
  final String? image;
  final String? destinationUrl;
  final String slot;
  const Advert({required this.id, required this.title, this.image, this.destinationUrl, required this.slot});
  factory Advert.fromJson(Map<String, dynamic> j) => Advert(
        id: _i(j['id']) ?? 0,
        title: _s(j['title']) ?? '',
        image: _file(j['banner_image']),
        destinationUrl: _s(j['destination_url']),
        slot: _s(j['placement_slot']) ?? 'home_row_4',
      );
}

class AppPage {
  final int id;
  final int pageNumber;
  final String slug;
  final String menuTitle;
  final String? iconName;
  final bool isVisible;
  final String? headerBanner;
  final String? introText;
  final String? customWebviewUrl;

  const AppPage({
    required this.id,
    required this.pageNumber,
    required this.slug,
    required this.menuTitle,
    this.iconName,
    this.isVisible = true,
    this.headerBanner,
    this.introText,
    this.customWebviewUrl,
  });

  factory AppPage.fromJson(Map<String, dynamic> j) => AppPage(
        id: _i(j['id']) ?? 0,
        pageNumber: _i(j['page_number']) ?? 0,
        slug: _s(j['slug']) ?? '',
        menuTitle: _s(j['menu_title']) ?? '',
        iconName: _s(j['icon_name']),
        isVisible: j['is_visible'] == null ? true : _b(j['is_visible']),
        headerBanner: _file(j['header_banner']),
        introText: _s(j['intro_text']),
        customWebviewUrl: _s(j['custom_webview_url']),
      );

  /// Native route for this page, or null if it should open in the in-app browser.
  String? get route {
    if (customWebviewUrl != null) return null;
    return switch (pageNumber) {
      1 => '/',
      2 => '/news',
      3 => '/videos',
      4 => '/schedule',
      5 => '/studio',
      6 => '/podcasts',
      7 => '/events',
      8 => '/about',
      _ => '/page/$slug',
    };
  }
}

class CatchupVideo {
  final int id;
  final String title;
  final String? description;
  final String? thumbnail;
  final String url;
  final String? category;
  final DateTime? publishedAt;
  const CatchupVideo({
    required this.id,
    required this.title,
    this.description,
    this.thumbnail,
    required this.url,
    this.category,
    this.publishedAt,
  });
  factory CatchupVideo.fromJson(Map<String, dynamic> j) => CatchupVideo(
        id: _i(j['id']) ?? 0,
        title: _s(j['title']) ?? '',
        description: _s(j['description']),
        thumbnail: _file(j['thumbnail']),
        url: _s(j['video_stream_url']) ?? '',
        category: _s(j['category']),
        publishedAt: parseDate(j['published_at']),
      );
}

class Podcast {
  final int id;
  final String showTitle;
  final String? host;
  final String? coverArt;
  final String audioUrl;
  final int? durationMinutes;
  final DateTime? publishedAt;
  const Podcast({
    required this.id,
    required this.showTitle,
    this.host,
    this.coverArt,
    required this.audioUrl,
    this.durationMinutes,
    this.publishedAt,
  });
  factory Podcast.fromJson(Map<String, dynamic> j) => Podcast(
        id: _i(j['id']) ?? 0,
        showTitle: _s(j['show_title']) ?? '',
        host: _s(j['host_name']),
        coverArt: _file(j['cover_art']),
        audioUrl: _s(j['audio_file_url']) ?? '',
        durationMinutes: _i(j['duration_minutes']),
        publishedAt: parseDate(j['published_at']),
      );
}

class EventPromo {
  final int id;
  final String title;
  final DateTime? eventDate;
  final String? location;
  final String? poster;
  final String? description;
  final String? ticketUrl;
  const EventPromo({
    required this.id,
    required this.title,
    this.eventDate,
    this.location,
    this.poster,
    this.description,
    this.ticketUrl,
  });
  factory EventPromo.fromJson(Map<String, dynamic> j) => EventPromo(
        id: _i(j['id']) ?? 0,
        title: _s(j['title']) ?? '',
        eventDate: parseDate(j['event_date']),
        location: _s(j['location']),
        poster: _file(j['poster_image']),
        description: _s(j['description']),
        ticketUrl: _s(j['external_ticket_url']),
      );
}

const listenerRequestTypes = ['Song Request', 'Shoutout', 'Competition Entry'];

class ListenerRequest {
  final String name;
  final String? location;
  final String type;
  final String message;
  const ListenerRequest({required this.name, this.location, required this.type, required this.message});
  Map<String, dynamic> toJson() => {
        'listener_name': name,
        if (location != null && location!.isNotEmpty) 'location': location,
        'request_type': type,
        'message': message,
      };
}

class Presenter {
  final int id;
  final String name;
  final String? showName;
  final String? photo;
  final String? bio;
  final String? profileUrl;
  const Presenter({required this.id, required this.name, this.showName, this.photo, this.bio, this.profileUrl});
  factory Presenter.fromJson(Map<String, dynamic> j) => Presenter(
        id: _i(j['id']) ?? 0,
        name: _s(j['name']) ?? '',
        showName: _s(j['show_name']),
        photo: _file(j['photo']),
        bio: _s(j['bio']),
        profileUrl: _s(j['profile_url']),
      );
}
