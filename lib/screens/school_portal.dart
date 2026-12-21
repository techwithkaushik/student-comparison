import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

enum SchoolPortal {
  psp('PSP', 'rajpsp.rajasthan.gov.in', '/home/schoollogin.aspx'),
  udise('UDISE+', 'udiseplus.gov.in', '/login');

  const SchoolPortal(this.label, this.domain, this.path);
  final String label;
  final String domain;
  final String path;

  Uri get login => Uri.https(this == udise ? 'auth.$domain' : domain, path);

  bool allows(Uri? uri) =>
      uri != null &&
      uri.scheme == 'https' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      (uri.host == domain || uri.host.endsWith('.$domain'));

  void open(BuildContext context, String school) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _PortalPage(portal: this, school: school),
    ));
  }
}

class PortalButtons extends StatelessWidget {
  const PortalButtons({super.key, required this.school});
  final String school;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final portal in SchoolPortal.values)
            FilledButton.tonalIcon(
              onPressed: () => portal.open(context, school),
              icon: const Icon(Icons.login, size: 18),
              label: Text('${portal.label} Login'),
            ),
        ],
      );
}

class _PortalPage extends StatefulWidget {
  const _PortalPage({required this.portal, required this.school});
  final SchoolPortal portal;
  final String school;

  @override
  State<_PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<_PortalPage> {
  InAppWebViewController? browser;
  late String host = widget.portal.login.host;
  int progress = 0;
  bool failed = false;

  Future<void> back() async {
    final web = browser;
    if (web != null && await web.canGoBack()) {
      if (mounted) await web.goBack();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  void showError() {
    if (mounted) setState(() => failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final portal = widget.portal;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: back),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${portal.label} · ${widget.school}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(host, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh),
              onPressed: () => browser?.reload(),
            ),
            IconButton(
              tooltip: 'Close portal',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(portal.login.toString())),
                initialSettings: InAppWebViewSettings(
                  incognito: true,
                  useShouldOverrideUrlLoading: true,
                  useWideViewPort: true,
                  loadWithOverviewMode: true,
                  supportZoom: true,
                  builtInZoomControls: true,
                  displayZoomControls: false,
                  allowFileAccess: false,
                  allowContentAccess: false,
                ),
                onWebViewCreated: (controller) => browser = controller,
                shouldOverrideUrlLoading: (_, action) async {
                  if (!action.isForMainFrame || portal.allows(action.request.url)) {
                    return NavigationActionPolicy.ALLOW;
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Link outside this portal blocked')),
                    );
                  }
                  return NavigationActionPolicy.CANCEL;
                },
                onLoadStart: (controller, url) {
                  if (!mounted) return;
                  if (!portal.allows(url)) {
                    controller.stopLoading();
                    showError();
                    return;
                  }
                  setState(() {
                    failed = false;
                    host = url!.host;
                    progress = 0;
                  });
                },
                onProgressChanged: (_, value) {
                  if (mounted) setState(() => progress = value);
                },
                onReceivedError: (_, request, error) {
                  if (request.isForMainFrame == true) showError();
                },
              ),
              if (!failed && progress < 100)
                Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(
                    value: progress == 0 ? null : progress / 100,
                  ),
                ),
              if (failed)
                ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Could not open ${portal.label}'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => browser?.loadUrl(
                            urlRequest: URLRequest(url: WebUri(portal.login.toString())),
                          ),
                          child: const Text('Return to login'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
