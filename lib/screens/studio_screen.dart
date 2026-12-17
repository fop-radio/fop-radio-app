import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../models/cms.dart';
import '../providers/cms_providers.dart';
import '../providers/core_providers.dart';
import '../services/sip_service.dart';
import '../widgets/common.dart';

/// Screen 5: one-tap SIP studio caller and the listener request form.
/// Requests are saved in the CMS and emailed to the studio by a CMS flow.
class StudioScreen extends ConsumerWidget {
  const StudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: screenAppBar(context, screenTitle(ref, 5, 'Call the Studio')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: const [
        PageHeader(pageNumber: 5),
        ContentWidth(maxWidth: 620, child: _CallSection()),
        ContentWidth(maxWidth: 620, child: SectionTitle('Requests & shoutouts')),
        ContentWidth(maxWidth: 620, child: _RequestForm()),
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
    final lineOpen = (cfg?.isStudioLineOpen ?? false) && (cfg?.sipConfigured ?? false);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, Color(0xFF1A2A8A)],
        ),
        boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: call.isActive
              ? _CallHud(call: call, notifier: n)
              : Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: lineOpen ? const Color(0xFF34C759) : Colors.white38, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(lineOpen ? 'STUDIO LINE OPEN' : 'STUDIO LINE CLOSED',
                        style: const TextStyle(letterSpacing: 1.6, fontWeight: FontWeight.w900, color: Colors.white, fontSize: 13)),
                  ]),
                  const SizedBox(height: 18),
                  // Big round phone button
                  Material(
                    color: lineOpen ? AppColors.orange : Colors.white24,
                    shape: const CircleBorder(),
                    elevation: lineOpen ? 6 : 0,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: lineOpen ? n.callStudio : null,
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: Icon(Icons.phone_in_talk_rounded, size: 46, color: lineOpen ? AppColors.navy : Colors.white54),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Call Studio Live',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: lineOpen ? Colors.white : Colors.white60)),
                  const SizedBox(height: 6),
                  Text(
                    lineOpen
                        ? 'Talk to the presenter on air. The radio pauses while you are on the call.'
                        : 'Listen out for when we open the phones, or send a request below.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                  if (call.message != null && (call.status == CallStatus.failed || call.status == CallStatus.ended)) ...[
                    const SizedBox(height: 12),
                    Text(call.message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: call.status == CallStatus.failed ? AppColors.orangeSoft : Colors.white, fontWeight: FontWeight.w600)),
                  ],
                  if (kIsWeb && lineOpen) ...[
                    const SizedBox(height: 8),
                    const Text('Your browser will ask for microphone access.', style: TextStyle(fontSize: 11, color: Colors.white54)),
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
            color: active ? Colors.white : Colors.white.withValues(alpha: 0.14),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 62, height: 62, child: Icon(icon, color: active ? AppColors.navy : Colors.white)),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]);

    return Column(children: [
      Text(connected ? 'ON AIR LINE' : 'CONNECTING',
          style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.w900, color: connected ? AppColors.orangeSoft : Colors.white60)),
      const SizedBox(height: 6),
      Text(connected ? formatDuration(elapsed) : '…',
          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w300, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
      const SizedBox(height: 4),
      Text(c.message ?? '', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
      if (connected) ...[
        const SizedBox(height: 6),
        Text(
          kIsWeb
              ? 'For the clearest sound, use earphones.'
              : c.speaker
                  ? 'Loudspeaker can cause echo. Tap Speaker to go back to the earpiece.'
                  : 'Hold the phone to your ear, like a normal call.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
      const SizedBox(height: 20),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        roundBtn(c.muted ? Icons.mic_off_rounded : Icons.mic_rounded, c.muted ? 'Unmute' : 'Mute', c.muted, connected ? n.toggleMute : null),
        if (!kIsWeb) roundBtn(Icons.volume_up_rounded, 'Speaker', c.speaker, connected ? n.toggleSpeaker : null),
      ]),
      const SizedBox(height: 20),
      Material(
        color: AppColors.live,
        shape: const CircleBorder(),
        elevation: 4,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: n.hangUp,
          child: const SizedBox(width: 74, height: 74, child: Icon(Icons.call_end_rounded, size: 34, color: Colors.white)),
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

  static const _icons = {
    'Song Request': Icons.queue_music_rounded,
    'Shoutout': Icons.campaign_rounded,
    'Competition Entry': Icons.emoji_events_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (final t in listenerRequestTypes)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _TypeCard(
                    icon: _icons[t] ?? Icons.message_rounded,
                    label: t.replaceAll(' Entry', ''),
                    selected: _type == t,
                    onTap: () => setState(() => _type = t),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          TextFormField(
            controller: _name,
            maxLength: 80,
            textInputAction: TextInputAction.next,
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person_rounded), counterText: ''),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please tell us your name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _location,
            maxLength: 120,
            textInputAction: TextInputAction.next,
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Where are you listening from? (optional)', prefixIcon: Icon(Icons.place_rounded), counterText: ''),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _message,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            // Keep the Send button visible below the message box while typing.
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 200),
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
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_rounded),
            label: const Text('Send to the studio'),
          ),
          const SizedBox(height: 8),
          const Text('Your message goes straight to the studio team.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.orangeTint : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.orange : AppColors.border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(children: [
              Icon(icon, color: selected ? AppColors.orangeText : AppColors.navy),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: selected ? FontWeight.w900 : FontWeight.w600, color: AppColors.navy)),
              ),
            ]),
          ),
        ),
      );
}
