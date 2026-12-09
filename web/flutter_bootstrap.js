{{flutter_js}}
{{flutter_build_config}}

// Load without Flutter's built-in service worker. Offline caching is handled
// by web/sw.js, which never caches the live streams or CMS API responses.
_flutter.loader.load();
