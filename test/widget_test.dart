import 'package:flutter_test/flutter_test.dart';
import 'package:radio_app/core/util.dart';
import 'package:radio_app/models/cms.dart';
import 'package:radio_app/models/media.dart';

void main() {
  test('AppConfig parses the Directus singleton', () {
    final c = AppConfig.fromJson({
      'station_name': 'Test FM',
      'rsas_audio_stream_url': 'https://s/live',
      'rsas_low_bitrate_url': 'https://s/low',
      'is_tv_live': true,
      'radio_tv_stream_url': 'https://tv/live.m3u8',
      'listener_sip_username': '299-WS',
    });
    expect(c.stationName, 'Test FM');
    expect(c.canShowTv, isTrue);
    expect(c.streamUrl(dataSaver: true), 'https://s/low');
    expect(c.sipConfigured, isFalse);
  });

  test('AppPage maps page numbers to routes', () {
    expect(AppPage.fromJson({'page_number': 2, 'slug': 'news', 'menu_title': 'News'}).route, '/news');
    expect(AppPage.fromJson({'page_number': 8, 'slug': 'x', 'menu_title': 'X', 'custom_webview_url': 'https://a'}).route, isNull);
  });

  test('LibreTime track parsing', () {
    final t = TrackInfo.fromLibretime({
      'name': 'Artist &amp; Co - Song',
      'starts': '2026-12-08 20:00:00',
    })!;
    expect(t.artist, 'Artist & Co');
    expect(t.title, 'Song');
    expect(t.starts, isNotNull);
  });

  test('hex colours', () {
    expect(parseHexColor('#fff')?.toARGB32(), 0xFFFFFFFF);
    expect(parseHexColor('nope'), isNull);
  });
}
