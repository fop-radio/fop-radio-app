import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

@JS('Hls')
extension type _Hls._(JSObject _) implements JSObject {
  external factory _Hls();
  external static bool isSupported();
  external void loadSource(String src);
  external void attachMedia(web.HTMLMediaElement media);
  external void destroy();
}

@JS('Hls')
external JSAny? get _hlsGlobal;

final _registered = <String>{};
final _videos = <String, web.HTMLVideoElement>{};
final _players = <String, _Hls>{};

web.HTMLVideoElement _create(String url, bool controls) {
  final video = web.HTMLVideoElement()
    ..autoplay = true
    ..controls = controls
    ..playsInline = true;
  video.style
    ..width = '100%'
    ..height = '100%'
    ..backgroundColor = 'black'
    ..objectFit = 'contain';

  final nativeHls = video.canPlayType('application/vnd.apple.mpegurl').isNotEmpty;
  if (!nativeHls && _hlsGlobal != null && _Hls.isSupported()) {
    final hls = _Hls();
    hls.loadSource(url);
    hls.attachMedia(video);
    _players[url] = hls;
  } else {
    video.src = url; // Safari / iOS PWA, or MP4 fallback
  }
  return video;
}

/// One <video> element per URL, reused across rebuilds so the TV keeps playing
/// when it moves between the docked and full-screen layouts.
Widget buildHlsView(String url, {bool controls = true}) {
  final viewType = 'hls-view-${url.hashCode}-${controls ? 1 : 0}';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (int viewId) => _videos.putIfAbsent(url, () => _create(url, controls)),
    );
  }
  return HtmlElementView(viewType: viewType);
}

void setHlsMuted(String url, bool muted) => _videos[url]?.muted = muted;

void setHlsPlaying(String url, bool playing) {
  final v = _videos[url];
  if (v == null) return;
  if (playing) {
    v.play();
  } else {
    v.pause();
  }
}

void disposeHlsView(String url) {
  _players.remove(url)?.destroy();
  final v = _videos.remove(url);
  if (v != null) {
    v.pause();
    v.removeAttribute('src');
    v.load();
  }
}
