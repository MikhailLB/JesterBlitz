import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(JBColors.bgDeep)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _error = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _loading = false);
            }
          },
          onWebResourceError: (err) {
            if ((err.isForMainFrame ?? true) && mounted) {
              setState(() {
                _loading = false;
                _error = true;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JBColors.bgDeep,
      appBar: AppBar(
        backgroundColor: JBColors.purpleDark,
        foregroundColor: JBColors.goldLight,
        title: Text(widget.title, style: JBText.heading(20)),
        iconTheme: const IconThemeData(color: JBColors.goldLight),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            if (!_error) WebViewWidget(controller: _controller),
            if (_error) _ErrorView(onRetry: () {
              setState(() {
                _error = false;
                _loading = true;
              });
              _controller.loadRequest(Uri.parse(widget.url));
            }),
            if (_loading && !_error)
              const Center(
                child: CircularProgressIndicator(color: JBColors.gold),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, color: JBColors.gold, size: 56),
            const SizedBox(height: 16),
            Text(
              'Could not load the page.\nPlease check your connection.',
              textAlign: TextAlign.center,
              style: JBText.body(16),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: JBText.heading(18)),
            ),
          ],
        ),
      ),
    );
  }
}
