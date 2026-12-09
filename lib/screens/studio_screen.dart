import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../providers/core_providers.dart';
import '../services/sip_service.dart';
import '../widgets/common.dart';

/// Screen 5: one-tap SIP studio caller and the listener request form.
class StudioScreen extends ConsumerWidget {
  const StudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 5, 'Call the Studio')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: const [
        PageHeader(pageNumber: 5),
        _CallSection(),
        SectionTitle('Requests & shoutouts'),
        _RequestForm(),
      ]),
    );
  }
}

class _CallSection extends ConsumerWidget {
  const _CallSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(configProvider).value;
    final call = ref.watch(sipCallProvider);
    final n = ref.read(sipCallProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    final lineOpen = (cfg?.isStudioLineOpen ?? false) && (cfg?.sipConfigured ?? false);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: call.isActive
              ? _CallHud(call: call, notifier: n)
              : Column(children: [
                  Icon(Icons.mic_rounded, size: 44, color: lineOpen ? scheme.secondary : Colors.white24),
                  const SizedBox(height: 10),
                  Text(lineOpen ? 'The studio line is open' : 'The studio line is closed',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    lineOpen
                        ? 'Talk to the presenter live. The radio pauses while you are on the call.'
                        : 'Listen out for when we open the phones, or send a request below.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60),
                  ),
                  if (call.message != null && (call.status == CallStatus.failed || call.status == CallStatus.ended)) ...[
                    const SizedBox(height: 12),
                    Text(call.message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: call.status == CallStatus.failed ? Colors.orangeAccent : Colors.white70)),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.secondary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      onPressed: lineOpen ? n.callStudio : null,
                      icon: const Icon(Icons.call_rounded),
                      label: const Text('Call Studio Live'),
                    ),
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: 8),
                    const Text('Your browser will ask for microphone access.', style: TextStyle(fontSize: 11, color: Colors.white38)),
                  ],
                ]),
        ),
      ),
    );
  }
}

class _CallHud extends StatefulWidget {
  const _CallHud({required this.call, required this.notifier});
  final CallUiState call;
  final SipCallNotifier notifier;

  @override
  State<_CallHud> createState() => _CallHudState();
}

class _CallHudState extends State<_CallHud> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.call;
    final n = widget.notifier;
    final connected = c.status == CallStatus.inCall && c.connectedAt != null;
    final elapsed = connected ? DateTime.now().difference(c.connectedAt!) : Duration.zero;

    Widget roundBtn(IconData icon, String label, bool active, VoidCallback? onTap) => Column(children: [
          Material(
            color: active ? Colors.white : const Color(0xFF26262E),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 64, height: 64, child: Icon(icon, color: active ? Colors.black : Colors.white)),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]);

    return Column(children: [
      Text(connected ? 'ON AIR LINE' : 'CONNECTING',
          style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.w900, color: connected ? Colors.redAccent : Colors.white54)),
      const SizedBox(height: 8),
      Text(connected ? formatDuration(elapsed) : '…', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()])),
      const SizedBox(height: 4),
      Text(c.message ?? '', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
      const SizedBox(height: 22),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        roundBtn(c.muted ? Icons.mic_off_rounded : Icons.mic_rounded, c.muted ? 'Unmute' : 'Mute', c.muted, connected ? n.toggleMute : null),
        if (!kIsWeb)
          roundBtn(Icons.volume_up_rounded, 'Speaker', c.speaker, connected ? n.toggleSpeaker : null),
      ]),
      const SizedBox(height: 22),
      Material(
        color: Colors.red,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: n.hangUp,
          child: const SizedBox(width: 76, height: 76, child: Icon(Icons.call_end_rounded, size: 34, color: Colors.white)),
        ),
      ),
      const SizedBox(height: 6),
      const Text('Hang up', style: TextStyle(fontSize: 12, color: Colors.white70)),
    ]);
  }
}

class _RequestForm extends ConsumerStatefulWidget {
  const _RequestForm();
  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _message = TextEditingController();
  String _type = listenerRequestTypes.first;
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(directusApiProvider).submitRequest(ListenerRequest(
            name: _name.text.trim(),
            location: _location.text.trim(),
            type: _type,
            message: _message.text.trim(),
          ));
      _message.clear();
      messenger.showSnackBar(const SnackBar(content: Text('Sent to the studio. Keep listening!')));
    } on DioException catch (e) {
      final rateLimited = e.response?.statusCode == 429;
      messenger.showSnackBar(SnackBar(
        content: Text(rateLimited ? 'Too many requests. Please wait a moment.' : "Couldn't send your request. Please try again."),
      ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<String>(
            segments: [
              for (final t in listenerRequestTypes) ButtonSegment(value: t, label: Text(t.replaceAll(' Entry', ''), maxLines: 1)),
            ],
            selected: {_type},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Your name', counterText: ''),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please tell us your name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _location,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Where are you listening from? (optional)', counterText: ''),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _message,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: switch (_type) {
                'Song Request' => 'Song & artist, and who it is for',
                'Competition Entry' => 'Your answer',
                _ => 'Your shoutout',
              },
              alignLabelWithHint: true,
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please add a message' : null,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _sending ? null : _submit,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded),
            label: const Text('Send to the studio'),
          ),
        ]),
      ),
    );
  }
}
