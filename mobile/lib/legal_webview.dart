import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app_utils.dart' as app;

const Map<String, String> _nawaLegalTitles = <String, String>{
  'help.html': 'د مرستې مرکز',
  'terms.html': 'د کارولو شرایط',
  'privacy.html': 'د محرمیت تګلاره',
  'cookies.html': 'د کوکیز تګلاره',
  'community-rules.html': 'د ټولنې اصول',
  'account-deletion.html': 'د حساب حذف او غیرفعالول',
  'legal-notices.html': 'قانوني معلومات',
};

/// The allow-list of first-party legal/help documents that open in the app.
const Set<String> nawaLegalPagePaths = <String>{
  'help.html',
  'terms.html',
  'privacy.html',
  'cookies.html',
  'community-rules.html',
  'account-deletion.html',
  'legal-notices.html',
};

/// Builds a validated URL and normalizes the five supported application locales.
Uri nawaLegalPageUri(String path, {String language = 'ps'}) {
  final cleanPath = path.replaceFirst(RegExp(r'^/+'), '');
  if (!nawaLegalPagePaths.contains(cleanPath)) {
    throw ArgumentError.value(path, 'path', 'Unknown legal/help page.');
  }

  final requested = language.toLowerCase().split('-').first;
  final locale = requested == 'prs'
      ? 'fa'
      : const <String>{'ps', 'fa', 'en', 'ar', 'ur'}.contains(requested)
          ? requested
          : 'ps';
  return Uri.https('nawaaf.com', '/$cleanPath', <String, String>{'lang': locale});
}

String nawaLegalPageTitle(String path) {
  final cleanPath = path.replaceFirst(RegExp(r'^/+'), '');
  final title = _nawaLegalTitles[cleanPath];
  if (title == null) {
    throw ArgumentError.value(path, 'path', 'Unknown legal/help page.');
  }
  return title;
}

/// In-app browser for Nawa's legal and help pages.
///
/// Main-frame navigation failures and HTTP errors are surfaced to the user with
/// a SnackBar and a retry affordance. Opening never depends on canLaunchUrl.
class NawaLegalWebViewPage extends StatefulWidget {
  const NawaLegalWebViewPage({
    super.key,
    required this.uri,
    required this.title,
  });

  final Uri uri;
  final String title;

  @override
  State<NawaLegalWebViewPage> createState() => _NawaLegalWebViewPageState();
}

class _NawaLegalWebViewPageState extends State<NawaLegalWebViewPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _canGoBack = false;
  bool _bgSynced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bgSynced) {
      _bgSynced = true;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      unawaited(_controller.setBackgroundColor(
        isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      ));
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress.clamp(0, 100));
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _progress = 0;
              _loadFailed = false;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _progress = 100;
            });
            unawaited(_syncBackHistory());
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != false) _showLoadError();
          },
          onHttpError: (error) {
            final statusCode = error.response?.statusCode;
            final failedUri = error.request?.uri ?? error.response?.uri;
            final sameDocument = failedUri == null ||
                (failedUri.host == widget.uri.host &&
                    failedUri.path == widget.uri.path);
            if (statusCode != null && statusCode >= 400 && sameDocument) {
              _showLoadError(httpStatus: statusCode);
            }
          },
          onNavigationRequest: (request) {
            final target = Uri.tryParse(request.url);
            if (target == null) return NavigationDecision.prevent;
            if (target.scheme == 'https' || target.scheme == 'http') {
              return NavigationDecision.navigate;
            }
            if (target.scheme == 'mailto' || target.scheme == 'tel') {
              unawaited(_openExternal(target));
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    unawaited(_loadPage());
  }

  Future<void> _loadPage() async {
    try {
      await _controller.loadRequest(widget.uri);
    } catch (_) {
      _showLoadError();
    }
  }

  Future<void> _syncBackHistory() async {
    try {
      final canGoBack = await _controller.canGoBack();
      if (mounted && canGoBack != _canGoBack) {
        setState(() => _canGoBack = canGoBack);
      }
    } catch (_) {
      // The first navigation may still be initializing.
    }
  }

  Future<void> _handleBack() async {
    try {
      if (await _controller.canGoBack()) {
        await _controller.goBack();
        await _syncBackHistory();
        return;
      }
    } catch (_) {
      // Close the in-app browser if WebView history is unavailable.
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showLoadError();
      }
    } catch (_) {
      _showLoadError();
    }
  }

  void _showLoadError({int? httpStatus}) {
    if (!mounted || _loadFailed) return;
    setState(() {
      _isLoading = false;
      _loadFailed = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final message = app.tr(
        'پاڼه نه پرانیستل کېږي. د انټرنېټ اړیکه وګورئ او بیا هڅه وکړئ.',
      );
      final status = httpStatus == null ? '' : ' (HTTP $httpStatus)';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$message$status'),
            duration: const Duration(seconds: 8),
            backgroundColor: Theme.of(context).colorScheme.error,
            action: SnackBarAction(
              label: app.tr('بیا هڅه'),
              textColor: Theme.of(context).colorScheme.onError,
              onPressed: _retry,
            ),
          ),
        );
    });
  }

  void _retry() {
    if (!mounted) return;
    setState(() {
      _progress = 0;
      _isLoading = true;
      _loadFailed = false;
    });
    unawaited(_loadPage());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleBack());
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: IconButton(
            tooltip: app.tr('بېرته'),
            onPressed: _handleBack,
            icon: const BackButtonIcon(),
          ),
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            IconButton(
              tooltip: app.tr('بیا پورته کول'),
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: _isLoading
                ? LinearProgressIndicator(
                    value: _progress == 0 ? null : _progress / 100,
                    minHeight: 3,
                  )
                : const SizedBox(height: 3),
          ),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            WebViewWidget(controller: _controller),
            if (_loadFailed)
              ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.cloud_off_outlined,
                          size: 48,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          app.tr('پاڼه نه پرانیستل کېږي'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          app.tr('د انټرنېټ اړیکه وګورئ او بیا هڅه وکړئ.'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _retry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(app.tr('بیا هڅه')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
