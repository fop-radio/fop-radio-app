import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Opens sponsor ads, ticket links and extra menu pages in an in-app browser
/// sheet with a close button. Background radio keeps playing. On the PWA it
/// opens a new browser tab, since iframes are blocked by most sites.
class InAppBrowser {
  InAppBrowser._();

  static Future<void> open(BuildContext context, String? url, {String? title}) async {
    if (url == null || url.trim().isEmpty) return;
    final trimmed = url.trim();

    // App-internal routes (e.g. "/news/12") navigate instead.
    if (trimmed.startsWith('/')) {
      context.go(trimmed);
      return;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return;

    if (kIsWeb || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
      return;
    }

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      enableDrag: false, // let the page scroll instead of dragging the sheet
      backgroundColor: const Color(0xFF121216),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => FractionallySizedBox(heightFactor: 0.94, child: _BrowserSheet(uri: uri, title: title)),
    );
  }
}

class _BrowserSheet extends StatefulWidget {
  const _BrowserSheet({required this.uri, this.title});
  final Uri uri;
  final String? title;

  @override
  State<_BrowserSheet> createState() => _BrowserSheetState();
}

class _BrowserSheetState extends State<_BrowserSheet> {
  late final WebViewController _controller;
  double _progress = 0;
  late String _title = widget.title ?? widget.uri.host;

  @override
  void initState() {
    super.initState();
    // Platform defaults require a user tap before page media plays, so a
    // sponsor's video can't take the audio focus from the radio by itself.
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100);
          },
          onPageFinished: (_) async {
            if (widget.title != null) return;
            final t = await _controller.getTitle();
            if (mounted && t != null && t.isNotEmpty) setState(() => _title = t);
          },
        ),
      )
      ..loadRequest(widget.uri);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: Row(children: [
            IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop()),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(widget.uri.host, style: const TextStyle(fontSize: 11, color: Colors.white54)),
              ]),
            ),
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              onPressed: () async {
                if (await _controller.canGoBack()) await _controller.goBack();
              },
            ),
            IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh_rounded), onPressed: () => _controller.reload()),
            IconButton(
              tooltip: 'Open in browser',
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => launchUrl(widget.uri, mode: LaunchMode.externalApplication),
            ),
          ]),
        ),
        if (_progress < 1) LinearProgressIndicator(value: _progress, minHeight: 2),
        Expanded(child: WebViewWidget(controller: _controller)),
      ],
    );
  }
}
