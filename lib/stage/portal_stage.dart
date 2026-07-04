import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../gateway/blitz_vault.dart';
import '../gateway/device_agent.dart';
import '../gateway/net_sensor.dart';
import '../gateway/push_bridge.dart';
import '../theme.dart';
import 'offline_curtain.dart';

// ============================================================
// PORTAL STAGE — Full-screen WebView shell (gray-mode UI)
// ============================================================
// Mounted only when the oracle hands us a content URL. Every
// notable bug we've ever shipped on the gray side has lived in
// this file, so it has more comments than logic on purpose.
//
// Critical invariants:
//   • Scaffold.resizeToAvoidBottomInset == false  — Android does
//     `adjustResize` for us; doubling up causes layout jitter on
//     each keystroke.
//   • Status-bar inset is added as portrait padding ONLY (the
//     landscape orientation is immersive).
//   • In landscape we also add viewPadding.left/right so the
//     WebView never spans the camera-notch cutout.
//   • JS injections fire from `onPageFinished` and after every
//     SPA `pushState`/`replaceState`/`popstate` so single-page
//     casino frontends keep the right viewport.
//   • `behavior: 'auto'` for `scrollIntoView` (NOT 'smooth') —
//     smooth scroll fights the IME animation and produces a
//     visible keyboard "snap-back".
//   • The native WebView error page is hidden BEFORE we run any
//     DNS probe — without this users see Android's broken-robot
//     screen for several seconds when DNS resolution drops.
// ============================================================

/// Pre-warm hook called via deferred-loaded import. The current
/// WebView platform has no documented warm-up call we can rely
/// on, but we keep the function so the boot stage can `await`
/// the deferred library being loaded before route swap.
Future<void> primePortalEngine() async {}

class PortalStage extends StatefulWidget {
  const PortalStage({
    super.key,
    required this.entryUrl,
    required this.vault,
    required this.pushBridge,
    required this.netSensor,
  });

  final String entryUrl;
  final BlitzVault vault;
  final PushBridge pushBridge;
  final NetSensor netSensor;

  @override
  State<PortalStage> createState() => _PortalStageState();
}

class _PortalStageState extends State<PortalStage>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _veil = true;
  bool _offlineShown = false;

  String? _lastMainFrameUrl;
  int _redirectRetries = 0;

  Timer? _offlineDebounce;
  StreamSubscription<List<ConnectivityResult>>? _pulseSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(DeviceAgent.instance.userAgent)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(_buildDelegate())
      ..enableZoom(false);

    _wireAndroidController();

    _web.loadRequest(Uri.parse(widget.entryUrl));

    widget.pushBridge.onLiveUrl = (url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    _pulseSub = widget.netSensor.pulse.listen(_onConnectivityTick);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _enterImmersive();
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _onConnectivityTick(List<ConnectivityResult> results) {
    final allDown =
        results.isNotEmpty && results.every((r) => r == ConnectivityResult.none);
    if (!allDown) {
      _offlineDebounce?.cancel();
      _offlineDebounce = null;
      return;
    }
    // 700ms swallow window — invisible to the user but kills the
    // VPN-flicker false positive observed in AdventureRoad.
    _offlineDebounce?.cancel();
    _offlineDebounce =
        Timer(const Duration(milliseconds: 700), _gotoOfflineDirect);
  }

  void _wireAndroidController() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;

    final ctrl = _web.platform as AndroidWebViewController;
    ctrl.setMediaPlaybackRequiresUserGesture(false);
    ctrl.setOnShowFileSelector(_pickFiles);

    final cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(ctrl, true);
  }

  NavigationDelegate _buildDelegate() {
    return NavigationDelegate(
      onPageStarted: (_) {
        if (mounted) setState(() => _veil = true);
      },
      onPageFinished: (_) {
        if (mounted) setState(() => _veil = false);
        _redirectRetries = 0;
        _injectSafeAreaWipe();
        _injectKeyboardScroll();
      },
      onWebResourceError: _onResourceError,
      onHttpError: (_) {},
      onNavigationRequest: (req) {
        final uri = Uri.tryParse(req.url);
        if (uri == null) return NavigationDecision.prevent;

        switch (uri.scheme) {
          case 'http':
          case 'https':
          case 'about':
          case 'data':
          case 'blob':
            if (req.isMainFrame) _lastMainFrameUrl = req.url;
            return NavigationDecision.navigate;
          default:
            _launchExternal(uri);
            return NavigationDecision.prevent;
        }
      },
    );
  }

  void _onResourceError(WebResourceError error) {
    if (error.isForMainFrame != true) return;

    final blurb = error.description.toLowerCase();
    final code = error.errorCode;

    // Affiliate redirect chains sometimes loop. Retry up to 3
    // times from the last good URL before giving up.
    final loopsy = blurb.contains('too_many_redirects') ||
        blurb.contains('too many redirects') ||
        code == -1007 ||
        code == -9;
    if (loopsy && _lastMainFrameUrl != null && _redirectRetries < 3) {
      _redirectRetries++;
      _web.loadRequest(Uri.parse(_lastMainFrameUrl!));
      return;
    }

    // Cover Android's native error page IMMEDIATELY — the styled
    // veil sits on top of the WebView until the offline curtain
    // takes over, so the user never sees the broken-robot screen.
    if (mounted) setState(() => _veil = true);

    final dnsy = blurb.contains('name_not_resolved') ||
        blurb.contains('err_name_not_resolved') ||
        blurb.contains('internet_disconnected') ||
        blurb.contains('network_changed') ||
        code == -105 || // ERR_NAME_NOT_RESOLVED
        code == -106 || // ERR_INTERNET_DISCONNECTED
        code == -21; //   ERR_NETWORK_CHANGED

    if (dnsy) {
      _gotoOfflineDirect();
    } else {
      _gotoOfflineIfDown();
    }
  }

  Future<void> _gotoOfflineIfDown() async {
    if (_offlineShown) return;
    final reachable = await widget.netSensor.isReachable();
    if (reachable || !mounted) return;
    _gotoOfflineDirect();
  }

  Future<void> _gotoOfflineDirect() async {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;

    final current = await _web.currentUrl() ?? widget.entryUrl;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineCurtain(
          onRetryBuild: (_) => PortalStage(
            entryUrl: current,
            vault: widget.vault,
            pushBridge: widget.pushBridge,
            netSensor: widget.netSensor,
          ),
        ),
      ),
    );
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: params.mode == FileSelectorMode.openMultiple,
        type: FileType.any,
      );
      if (result == null) return const [];
      return result.files
          .where((f) => f.path != null)
          .map((f) => Uri.file(f.path!).toString())
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // -------------------- JS injections --------------------

  /// Removes the site's safe-area paddings — required because
  /// many partner pages assume browser chrome adds the iOS
  /// safe-area insets and otherwise leave a coloured band at the
  /// top of the page.
  void _injectSafeAreaWipe() {
    _web.runJavaScript(r'''
(function () {
  if (window.__jbSiteAreaWiper) return;
  window.__jbSiteAreaWiper = true;

  var STYLE_ID = '__jbSiteAreaCss';
  // IMPORTANT: only neutralise the safe-area CSS custom properties so that
  // sites relying on env(safe-area-inset-*) don't leave a coloured band at
  // the top. We must NOT touch padding/margin on html/body/#app/#root — those
  // hold the site's OWN layout (columns, gutters). Zeroing them collapses the
  // page against the screen edge. padding-top is stripped ONLY from known
  // service wrappers (.app-header etc.), never from structural containers,
  // and left/right/margin are never modified.
  var CSS = [
    ':root{',
      '--safe-area-inset-top:0px!important;',
      '--safe-area-inset-right:0px!important;',
      '--safe-area-inset-bottom:0px!important;',
      '--safe-area-inset-left:0px!important;',
      '--sat:0px!important;--sar:0px!important;',
      '--sab:0px!important;--sal:0px!important;',
      '--safe-top:0px!important;--safe-right:0px!important;',
      '--safe-bottom:0px!important;--safe-left:0px!important;',
    '}',
    '.gameview-mobile-header,.app-header{',
      'padding-top:0!important;',
      'margin-top:0!important;',
    '}'
  ].join('');

  function kbOpen() {
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }

  function apply() {
    if (kbOpen()) return;
    var head = document.head || document.documentElement;
    if (!head) return;

    var meta = document.querySelector('meta[name="viewport"]');
    if (meta && !/viewport-fit\s*=\s*contain/i.test(
        meta.getAttribute('content') || '')) {
      var c = (meta.getAttribute('content') || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      meta.setAttribute(
        'content',
        c + (c ? ', ' : '') + 'viewport-fit=contain'
      );
    }

    var styleEl = document.getElementById(STYLE_ID);
    if (!styleEl) {
      styleEl = document.createElement('style');
      styleEl.id = STYLE_ID;
      head.appendChild(styleEl);
    }
    if (styleEl.textContent !== CSS) styleEl.textContent = CSS;
    if (head.lastElementChild !== styleEl) head.appendChild(styleEl);
  }

  apply();

  ['pushState', 'replaceState'].forEach(function (fn) {
    var orig = history[fn];
    history[fn] = function () {
      var r = orig.apply(this, arguments);
      setTimeout(apply, 90);
      setTimeout(apply, 420);
      return r;
    };
  });
  window.addEventListener('popstate', function () {
    setTimeout(apply, 90);
  });

  setInterval(apply, 2600);
})();
''');
  }

  /// Scrolls focused inputs into view above the soft keyboard.
  /// `behavior: 'auto'` is mandatory — `smooth` collides with the
  /// keyboard animation and causes a visible snap-back jitter.
  /// Single `setTimeout(... , 350)` after focusin (NOT three
  /// timers at 250/500/800 ms).
  void _injectKeyboardScroll() {
    _web.runJavaScript(r'''
(function () {
  if (window.__jbKbFix) return;
  window.__jbKbFix = true;

  function isEditable(node) {
    if (!node) return false;
    var t = node.tagName;
    return t === 'INPUT' || t === 'TEXTAREA' || node.isContentEditable === true;
  }

  function bring() {
    var node = document.activeElement;
    if (!isEditable(node)) return;
    var vv = window.visualViewport;
    if (vv) {
      var rect = node.getBoundingClientRect();
      var bottom = vv.offsetTop + vv.height;
      if (rect.bottom > bottom - 20 || rect.top < vv.offsetTop) {
        node.scrollIntoView({ behavior: 'auto', block: 'nearest' });
      }
    } else {
      node.scrollIntoView({ behavior: 'auto', block: 'nearest' });
    }
  }

  document.addEventListener('focusin', function (e) {
    if (isEditable(e.target)) setTimeout(bring, 350);
  });

  if (window.visualViewport) {
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function () {
      var h = window.visualViewport.height;
      if (h < prev) setTimeout(bring, 120);
      prev = h;
    });
  }
})();
''');
  }

  // -------------------- lifecycle --------------------

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _offlineDebounce?.cancel();
    _pulseSub?.cancel();
    widget.pushBridge.onLiveUrl = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  Future<bool> _onBackPress() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
    // Never let the system back press exit the app — gray flow
    // is one-screen by design.
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.of(context);
    final isLandscape = view.orientation == Orientation.landscape;

    // Status-bar in portrait; camera-notch in landscape.
    final EdgeInsets padding = isLandscape
        ? EdgeInsets.only(
            left: view.viewPadding.left,
            right: view.viewPadding.right,
          )
        : EdgeInsets.only(top: view.viewPadding.top);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _onBackPress();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false, // see header invariants
        body: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: padding,
              child: WebViewWidget(controller: _web),
            ),
            if (_veil)
              Container(
                color: Colors.black.withValues(alpha: 0.55),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(JBColors.gold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
