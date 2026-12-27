import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

// The season's only file that uses webview_flutter. The rest talks to it
// through [SeasonSurfaceBuilder], so tests need no platform view.

class SeasonSurfaceArgs {
  final String html;

  /// What the artwork said on the `VDScene` channel.
  final ValueChanged<String> onMessage;
  final VoidCallback onLoaded;

  const SeasonSurfaceArgs({
    required this.html,
    required this.onMessage,
    required this.onLoaded,
  });
}

typedef SeasonSurfaceBuilder =
    Widget Function(BuildContext context, SeasonSurfaceArgs args);

/// Only the initial load of the string; every other navigation is refused.
bool seasonNavigationAllowed(String url, {required bool loaded}) =>
    !loaded && url == 'about:blank';

Widget seasonWebViewSurface(BuildContext context, SeasonSurfaceArgs args) =>
    _SeasonWebView(args: args);

class _SeasonWebView extends StatefulWidget {
  final SeasonSurfaceArgs args;
  const _SeasonWebView({required this.args});

  @override
  State<_SeasonWebView> createState() => _SeasonWebViewState();
}

class _SeasonWebViewState extends State<_SeasonWebView> {
  late final WebViewController _controller = _build();
  bool _loaded = false;

  WebViewController _build() {
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'VDScene',
        onMessageReceived: (m) {
          if (mounted) widget.args.onMessage(m.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) =>
              seasonNavigationAllowed(req.url, loaded: _loaded)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onPageFinished: (_) {
            _loaded = true;
            if (mounted) widget.args.onLoaded();
          },
        ),
      );
    final platform = c.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setAllowFileAccess(false));
      unawaited(platform.setAllowContentAccess(false));
      unawaited(platform.setGeolocationEnabled(false));
    }
    // No base URL: the page has no origin, so no cookies or storage of ours.
    unawaited(c.loadHtmlString(widget.args.html));
    return c;
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}
