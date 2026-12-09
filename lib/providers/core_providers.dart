import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/artwork_service.dart';
import '../services/audio_handler.dart';
import '../services/directus_api.dart';

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override in main'));

/// Overridden in main() with the handler returned by AudioService.init.
final audioHandlerProvider = Provider<RadioAudioHandler>((ref) => throw UnimplementedError('override in main'));

final directusApiProvider = Provider<DirectusApi>((ref) => DirectusApi());

final artworkServiceProvider = Provider<ArtworkService>((ref) => ArtworkService());

/// Polls [fetch] every [every]. It emits only when the value's [signature]
/// changes, so widgets don't rebuild on identical data. Errors after the
/// first success are swallowed, keeping the last good value on screen.
Stream<T> poll<T>(
  Future<T> Function() fetch,
  Duration every, {
  String Function(T value)? signature,
}) async* {
  String? last;
  var hasValue = false;
  while (true) {
    try {
      final v = await fetch();
      final sig = signature?.call(v);
      if (!hasValue || sig == null || sig != last) {
        last = sig;
        hasValue = true;
        yield v;
      }
    } catch (_) {
      if (!hasValue) rethrow;
    }
    await Future<void>.delayed(every);
  }
}
