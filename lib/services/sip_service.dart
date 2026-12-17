import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:sip_ua/sip_ua.dart';

import '../core/env.dart';
import '../models/cms.dart';
import '../providers/audio_providers.dart';
import '../providers/cms_providers.dart';
import '../providers/tv_provider.dart';

enum CallStatus { idle, connecting, registering, ringing, inCall, ending, ended, failed }

class CallUiState {
  final CallStatus status;
  final bool muted;
  final bool speaker;
  final DateTime? connectedAt;
  final String? message;

  const CallUiState({
    this.status = CallStatus.idle,
    this.muted = false,
    this.speaker = false,
    this.connectedAt,
    this.message,
  });

  bool get isActive => switch (status) {
        CallStatus.connecting || CallStatus.registering || CallStatus.ringing || CallStatus.inCall || CallStatus.ending => true,
        _ => false,
      };

  CallUiState copyWith({CallStatus? status, bool? muted, bool? speaker, DateTime? connectedAt, String? message}) => CallUiState(
        status: status ?? this.status,
        muted: muted ?? this.muted,
        speaker: speaker ?? this.speaker,
        connectedAt: connectedAt ?? this.connectedAt,
        message: message ?? this.message,
      );
}

/// One-tap "Call Studio" over SIP/WebSocket (MikoPBX WebRTC endpoint).
///
/// The flow follows the brief: pause radio, register silently with the CMS
/// credentials, dial `studio_sip_extension`, show the call HUD, then on
/// hang-up unregister, stop the UA and resume radio.
class SipCallNotifier extends Notifier<CallUiState> implements SipUaHelperListener {
  final SIPUAHelper _helper = SIPUAHelper();
  Call? _call;
  MediaStream? _localStream;
  RTCVideoRenderer? _remoteRenderer; // needed on web to play remote audio
  Timer? _setupTimeout;
  bool _resumeAudio = false;
  AppConfig? _cfg;
  bool _cleaningUp = false;

  @override
  CallUiState build() {
    _helper.addSipUaHelperListener(this);
    ref.onDispose(() {
      _helper.removeSipUaHelperListener(this);
      _helper.stop();
    });
    return const CallUiState();
  }

  // ---- Public API ----------------------------------------------------------
  Future<void> callStudio() async {
    if (state.isActive) return;
    final cfg = ref.read(configProvider).value;
    if (cfg == null || !cfg.sipConfigured) {
      state = const CallUiState(status: CallStatus.failed, message: 'The studio line is not configured.');
      return;
    }
    if (!cfg.isStudioLineOpen) {
      state = const CallUiState(status: CallStatus.failed, message: 'The studio line is closed right now.');
      return;
    }
    _cfg = cfg;
    _cleaningUp = false;
    state = const CallUiState(status: CallStatus.connecting, message: 'Getting your microphone ready…');

    // Microphone first: this triggers the OS / browser permission prompt.
    //
    // Echo cancellation:
    //  - Android/iOS: `audio: true` makes flutter_webrtc apply its defaults,
    //    which switch ON acoustic echo cancellation (googEchoCancellation,
    //    googEchoCancellation2, googDAEchoCancellation) and noise suppression.
    //    A custom map would REPLACE those defaults, so we keep `true` here.
    //  - Web/PWA: standard MediaTrackConstraints, set explicitly.
    // Phone-call audio mode (earpiece, the phone's own echo canceller).
    await _enterCallAudio();
    final Map<String, dynamic> audioConstraints = kIsWeb
        ? {
            'audio': {'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true},
            'video': false,
          }
        : {'audio': true, 'video': false};
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(audioConstraints);
    } catch (_) {
      await _leaveCallAudio();
      state = const CallUiState(status: CallStatus.failed, message: 'Microphone permission is needed to call the studio.');
      return;
    }

    // Mix-minus on the listener's side: nothing from the station may play
    // during the call. The live stream (and Radio TV) carry the caller's own
    // voice a few seconds late, which the microphone would pick up as echo.
    if (ref.read(tvProvider).open) await ref.read(tvProvider.notifier).close();
    _resumeAudio = await ref.read(audioControllerProvider).interrupt();

    final username = cfg.listenerSipUsername!;
    final authUser = cfg.listenerSipAuthUser ??
        (username.endsWith(Env.sipWsSuffix) ? username.substring(0, username.length - Env.sipWsSuffix.length) : username);

    final settings = UaSettings()
      ..webSocketUrl = cfg.sipWssServer
      ..transportType = TransportType.WS
      ..uri = 'sip:$username@${cfg.sipDomain}'
      ..authorizationUser = authUser
      ..password = cfg.listenerSipPassword
      ..displayName = 'App Listener'
      ..userAgent = '${cfg.stationName} App'
      ..dtmfMode = DtmfMode.RFC2833
      ..register = true
      ..register_expires = 120
      ..iceServers = [
        if (cfg.stunServerUrl != null) {'urls': cfg.stunServerUrl!},
      ];
    settings.webSocketSettings.allowBadCertificate = false;

    state = state.copyWith(status: CallStatus.registering, message: 'Connecting to the studio…');
    _setupTimeout = Timer(const Duration(seconds: 25), () {
      if (state.status != CallStatus.inCall) _fail('No answer from the studio line. Please try again.');
    });

    try {
      await _helper.start(settings);
    } catch (e) {
      _fail('Could not reach the studio phone system.');
    }
  }

  void hangUp() {
    if (_call != null) {
      state = state.copyWith(status: CallStatus.ending, message: 'Hanging up…');
      try {
        _call!.hangup({'status_code': 603});
      } catch (_) {
        _cleanup('Call ended');
      }
    } else {
      _cleanup('Call cancelled');
    }
  }

  void toggleMute() {
    final call = _call;
    if (call == null) return;
    if (state.muted) {
      call.unmute(true, false);
    } else {
      call.mute(true, false);
    }
    state = state.copyWith(muted: !state.muted);
  }

  Future<void> toggleSpeaker() async {
    if (kIsWeb) return;
    final on = !state.speaker;
    await Helper.setSpeakerphoneOn(on);
    state = state.copyWith(speaker: on);
  }

  void reset() {
    if (!state.isActive) state = const CallUiState();
  }

  // ---- Internals -----------------------------------------------------------
  Future<void> _dial() async {
    final cfg = _cfg;
    if (cfg == null || _call != null || state.status != CallStatus.registering) return;
    state = state.copyWith(status: CallStatus.ringing, message: 'Calling the studio…');
    final ok = await _helper.call(
      'sip:${cfg.studioSipExtension}@${cfg.sipDomain}',
      voiceOnly: true,
      mediaStream: _localStream,
    );
    if (!ok) _fail('The call could not be started.');
  }

  void _fail(String message) => _cleanup(message, failed: true);

  Future<void> _cleanup(String message, {bool failed = false}) async {
    if (_cleaningUp) return;
    _cleaningUp = true;
    _setupTimeout?.cancel();
    _setupTimeout = null;
    try {
      _call?.hangup();
    } catch (_) {}
    _call = null;

    try {
      if (_helper.registered) await _helper.unregister();
    } catch (_) {}
    try {
      _helper.stop();
    } catch (_) {}

    for (final t in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _localStream?.dispose();
    _localStream = null;
    _remoteRenderer?.srcObject = null;
    await _remoteRenderer?.dispose();
    _remoteRenderer = null;
    if (!kIsWeb && state.speaker) {
      try {
        await Helper.setSpeakerphoneOn(false);
      } catch (_) {}
    }
    await _leaveCallAudio();

    state = CallUiState(status: failed ? CallStatus.failed : CallStatus.ended, message: message);
    await ref.read(audioControllerProvider).resume(_resumeAudio);
    _resumeAudio = false;
    _cleaningUp = false;
  }

  // ---- SipUaHelperListener -------------------------------------------------
  @override
  void registrationStateChanged(RegistrationState regState) {
    switch (regState.state) {
      case RegistrationStateEnum.REGISTERED:
        _dial();
      case RegistrationStateEnum.REGISTRATION_FAILED:
        if (state.status == CallStatus.registering) {
          _fail('The studio line rejected the connection (${regState.cause?.cause ?? 'registration failed'}).');
        }
      default:
        break;
    }
  }

  @override
  void transportStateChanged(TransportState transportState) {
    if (transportState.state == TransportStateEnum.DISCONNECTED &&
        (state.status == CallStatus.registering || state.status == CallStatus.connecting)) {
      _fail('Could not connect to the studio phone system.');
    }
  }

  @override
  void callStateChanged(Call call, CallState callState) {
    _call ??= call;
    switch (callState.state) {
      case CallStateEnum.CONNECTING:
      case CallStateEnum.PROGRESS:
        if (state.status != CallStatus.inCall) {
          state = state.copyWith(status: CallStatus.ringing, message: 'Ringing the studio…');
        }
      case CallStateEnum.ACCEPTED:
      case CallStateEnum.CONFIRMED:
        _setupTimeout?.cancel();
        if (state.status != CallStatus.inCall) {
          state = state.copyWith(status: CallStatus.inCall, connectedAt: DateTime.now(), message: 'You are live with the studio');
          // Like a normal phone call: start on the earpiece. Caller can switch
          // to loudspeaker with the speaker button.
          if (!kIsWeb) Helper.setSpeakerphoneOn(false).catchError((_) {});
        }
      case CallStateEnum.STREAM:
        if (callState.originator == Originator.remote && callState.stream != null) {
          _attachRemote(callState.stream!);
        }
      case CallStateEnum.MUTED:
        state = state.copyWith(muted: true);
      case CallStateEnum.UNMUTED:
        state = state.copyWith(muted: false);
      case CallStateEnum.ENDED:
        _cleanup('Thanks for calling!');
      case CallStateEnum.FAILED:
        final reason = callState.cause?.reason_phrase ?? callState.cause?.cause;
        final busy = callState.cause?.status_code == 486;
        _cleanup(busy ? 'The studio line is busy. Please try again shortly.' : 'Call ended${reason == null ? '' : ' ($reason)'}',
            failed: state.status != CallStatus.inCall && state.status != CallStatus.ending);
      default:
        break;
    }
  }

  /// Puts the phone into voice-call mode for the call. In the radio's music
  /// mode Android and iOS do not run their built-in echo cancellation and the
  /// studio's voice plays on the loudspeaker, where the microphone picks it up
  /// again: that is the echo the studio hears.
  Future<void> _enterCallAudio() async {
    if (kIsWeb) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetooth,
        avAudioSessionMode: AVAudioSessionMode.voiceChat,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.voiceCommunication,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientExclusive,
        androidWillPauseWhenDucked: true,
      ));
      await session.setActive(true);
    } catch (_) {}
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        // MODE_IN_COMMUNICATION + voice-call stream: turns on the hardware
        // echo canceller and routes the studio to the earpiece.
        await Helper.setAndroidAudioConfiguration(AndroidAudioConfiguration.communication);
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await Helper.setAppleAudioConfiguration(AppleAudioConfiguration(
          appleAudioCategory: AppleAudioCategory.playAndRecord,
          appleAudioCategoryOptions: {AppleAudioCategoryOption.allowBluetooth},
          appleAudioMode: AppleAudioMode.voiceChat,
        ));
      }
    } catch (_) {}
  }

  /// Back to music mode for the radio after the call.
  Future<void> _leaveCallAudio() async {
    if (kIsWeb) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await Helper.setAndroidAudioConfiguration(AndroidAudioConfiguration.media);
      }
    } catch (_) {}
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {}
  }

  Future<void> _attachRemote(MediaStream stream) async {
    // Native platforms play remote audio automatically. On web the stream
    // must be attached to a media element, which RTCVideoRenderer creates.
    if (!kIsWeb) return;
    _remoteRenderer ??= RTCVideoRenderer();
    await _remoteRenderer!.initialize();
    _remoteRenderer!.srcObject = stream;
  }

  @override
  void onNewMessage(SIPMessageRequest msg) {}

  @override
  void onNewNotify(Notify ntf) {}

  @override
  void onNewReinvite(ReInvite event) {}

  @override
  void onNewInfo(SipInfo info) {}
}

final sipCallProvider = NotifierProvider<SipCallNotifier, CallUiState>(SipCallNotifier.new);
