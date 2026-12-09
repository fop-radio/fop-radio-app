/// Platform switch for the web-only HLS player.
///
/// On web, `.m3u8` streams play through hls.js (loaded in web/index.html) in a
/// native <video> element, or natively on Safari. On Android/iOS the stub is
/// used and `video_player` handles HLS directly.
export 'hls_view_stub.dart' if (dart.library.js_interop) 'hls_view_web.dart';
