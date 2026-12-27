import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import '../database/database.dart';
import '../services/native_psp_xls_parser.dart';
import '../services/portal_reports.dart';
import '../student_features.dart';
import '../services/udise_profile.dart';
import '../services/udise_roster.dart';
import '../services/psp_sync_service.dart';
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

  // Only show a validated host or a protocol label, never SSO parameters.
  String blockedDestination(Uri? url) {
    if (url == null) return 'missing URL';
    if (url.scheme == 'https' || url.scheme == 'http') {
      if (RegExp(r'^[a-zA-Z0-9.-]+$').hasMatch(url.host)) {
        return '${url.scheme}://${url.host}${url.hasPort ? ":${url.port}" : ""}';
      }
    }
    return const {'about', 'blob', 'intent', 'data', 'javascript'}.contains(url.scheme)
        ? '${url.scheme}: link'
        : 'unsupported link';
  }

  Uri? secureRedirect(Uri? url) {
    if (this != udise || url == null || url.scheme != 'http' ||
        url.port != 80 || url.userInfo.isNotEmpty) {
      return null;
    }
    final secure = url.replace(scheme: 'https', port: 443);
    return allows(secure) ? secure : null;
  }

  // A new Student Module window may start blank before the SSO redirect.
  bool allowsNavigation(Uri? uri, {required bool child}) =>
      allows(uri) || (this == udise && child && uri?.removeFragment().toString() == 'about:blank');

  Future<void> open(BuildContext context, Map<String, dynamic> profile) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _PortalPage(portal: this, profile: profile),
    ));
  }
}

class PortalButtons extends StatelessWidget {
  const PortalButtons({super.key, required this.onOpen});
  final ValueChanged<SchoolPortal> onOpen;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final portal in SchoolPortal.values)
            FilledButton.tonalIcon(
              onPressed: () => onOpen(portal),
              icon: const Icon(Icons.login, size: 18),
              label: Text('${portal.label} Login'),
            ),
        ],
      );
}

class _PortalPage extends StatefulWidget {
  const _PortalPage({required this.portal, required this.profile, this.windowId});
  final int? windowId;
  final SchoolPortal portal;
  final Map<String, dynamic> profile;
  String get school => profile['schoolName']?.toString() ?? 'School';

  @override
  State<_PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<_PortalPage> {
  InAppWebViewController? browser;
  late String host = widget.portal.login.host;
  int progress = 0;
  bool failed = false;

  bool busy = false;
  bool get psp => widget.portal == SchoolPortal.psp;

  // Android routes target=_blank links through the existing WebView when
  // multiple windows are disabled. Keep the popup mode for window.opener SSO.
  late bool sameTab = widget.windowId == null && !psp;

  Timer? _poll;
  bool _reading = false;
  int _document = 0;
  String _syncStatus = '';

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _watchRoster(InAppWebViewController web) {
    if (psp) return;
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || _reading || busy || host != 'sdms.udiseplus.gov.in') return;
      _reading = true;
      final document = _document;
      bool valid() => mounted && document == _document && !busy;
      try {
        final url = await web.getUrl();
        if (!valid() || url?.origin != 'https://sdms.udiseplus.gov.in') return;
        final raw = await web.evaluateJavascript(source: 'window.udiseRosterState?.()');
        if (!valid() || raw is! String) return;
        final info = jsonDecode(raw) as Map<String, dynamic>;
        final total = info['total'] as int;
        final label = "${info['state']} · ${info['completed']}/$total";
        if (_syncStatus != label) setState(() => _syncStatus = label);
        if (info['ready'] != true || total < 1 || info['completed'] != total) return;
        final code = widget.profile['udiseCode'].toString().trim();
        final rows = <Map<String, dynamic>>[];
        final ids = <String>{};
        for (var offset = 0; offset < total; offset += 20) {
          if (!valid()) return;
          final chunk = await web.evaluateJavascript(
            source: 'window.takeUdiseRoster?.($offset)',
          );
          if (!valid()) return;
          if (chunk is! String) throw const FormatException('List closed');
          for (final item in jsonDecode(chunk) as List) {
            final row = rosterStudent(item as Map<String, dynamic>, code);
            if (!ids.add(row['studentId'].toString())) {
              throw const FormatException('Duplicate student');
            }
            rows.add(row);
          }
        }
        if (!valid() || rows.length != total) return;
        _poll?.cancel();
        setState(() => busy = true);
        try {
          await AppDatabase.instance.saveUdiseRoster(
            widget.profile['id'].toString(), code, rows,
          );
          if (mounted) setState(() => _syncStatus = 'Synced · $total students');
        } finally {
          if (mounted) setState(() => busy = false);
        }
      } catch (_) {
        if (mounted && document == _document) {
          _poll?.cancel();
          setState(() => _syncStatus = 'Sync failed · reload to retry');
        }
      } finally {
        _reading = false;
      }
    });
  }

  void blocked(Uri? url) {
    if (!mounted) return;
    final portal = widget.portal;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Blocked ${portal.blockedDestination(url)}'),
        duration: const Duration(seconds: 10),
        action: psp ? null : SnackBarAction(label: 'Browser', onPressed: openBrowserTab),
      ));
  }

  Future<void> toggleWindows() async {
    final web = browser;
    if (web == null || busy) return;
    final settings = await web.getSettings();
    if (!mounted || settings == null) return;
    settings.supportMultipleWindows = sameTab;
    await web.setSettings(settings: settings);
    if (mounted) setState(() => sameTab = !sameTab);
  }

  Future<void> openBrowserTab() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Open UDISE+ in a browser tab?'),
        content: const Text('Sign in again in the browser if prompted. Automatic roster sync works only in the app WebView. You can import a downloaded JSON file here.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Open')),
        ],
      ),
    );
    if (!mounted || proceed != true) return;
    try {
      // Start a separate login without passing cookies or a callback URL.
      await ChromeSafariBrowser().open(url: WebUri(widget.portal.login.toString()));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No compatible browser tab available.')),
        );
      }
    }
  }

  Future<Uint8List?> pickReport() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [psp ? 'xls' : 'json'],
      withData: true,
    );
    return result?.files.single.bytes;
  }

  Future<Uint8List> readDownload(DownloadStartRequest request) async {
    final url = request.url;
    if (url.scheme == 'blob') {
      final page = await browser!.getUrl();
      if (!widget.portal.allows(page) ||
          Uri.parse(url.toString().substring(5)).origin != page!.origin) {
        throw const FormatException('Invalid download origin');
      }
      final result = await browser!.callAsyncJavaScript(
        arguments: {'source': url.toString(), 'limit': maxReportSize},
        functionBody: '''
          const blob = await (await fetch(source)).blob();
          if (blob.size > limit) return null;
          return await new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(reader.result.split(',')[1]);
            reader.onerror = reject;
            reader.readAsDataURL(blob);
          });
        ''',
      );
      return base64Decode(result!.value as String);
    }
    if (!widget.portal.allows(url)) throw const FormatException('Invalid URL');
    final cookies = await CookieManager.instance().getCookies(url: url);
    return downloadReportBytes(
      Uri.parse(url.toString()),
      cookies.map((c) => '${c.name}=${c.value}').join('; '),
      request.userAgent,
    );
  }

  Future<Uint8List> currentJson() async {
    if (!widget.portal.allows(await browser!.getUrl())) {
      throw const FormatException('Invalid origin');
    }
    final text = await browser!.evaluateJavascript(
      source: 'document.body.innerText',
    );
    return utf8.encode(text as String);
  }

  Future<void> syncProfile() async {
    if (!studentEditingEnabled) return;
    final web = browser;
    if (busy || web == null || psp) return;
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!widget.portal.allows(await web.getUrl())) return;
      final raw = await web.evaluateJavascript(
        source: 'window.readUdiseStudent?.() ?? null',
      );
      if (!mounted) return;
      if (raw is! String || raw.isEmpty) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Open Student List → Edit Profile and wait for the student details to load.'),
        ));
        return;
      }
      final code = widget.profile['udiseCode'].toString().trim();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final student = studentProfile(data, code);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Sync this student?'),
          content: Text("${student['studentName']} · ID ${student['studentId']}\n"
              "${widget.school} · $code\n\n"
              "Check the student and school. Only this local profile will be updated."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sync')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await AppDatabase.instance.syncUdiseProfile(
        widget.profile['id'].toString(), code, student,
      );
      if (mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('Student profile synced')));
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Profile sync failed. Check the school, student ID and PEN.'),
        ));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sync(Future<Uint8List?> Function() source) async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    final profile = widget.profile;
    final id = profile['id'].toString();
    final code = profile[psp ? 'pspCode' : 'udiseCode']?.toString().trim() ?? '';
    final label = widget.portal.label;
    final db = AppDatabase.instance;
    var saved = false;
    try {
      final bytes = await source();
      if (!mounted || bytes == null) return;
      if (bytes.isEmpty || bytes.length > maxReportSize || code.isEmpty) {
        throw const FormatException('Invalid report');
      }

      Future<void> replace(List<Map<String, dynamic>> rows) async {
        if (!mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text('Sync ${rows.length} $label students?'),
            content: Text('${widget.school} · $code\n\nConfirm this is the full report for this school. It will replace all existing $label students for this profile.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sync')),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        if (psp) {
          await savePspReport(id, bytes);
          await db.replacePspRows(rows, profileId: id);
        } else {
          await db.replaceUdiseRows(rows, profileId: id);
        }
        saved = true;
      }

      if (psp) {
        await PspSyncService(
          downloadReport: () async => bytes,
          parseReport: NativePspXlsParser().parseReport,
          replaceRows: replace,
        ).sync();
      } else {
        await replace(udiseStudents(bytes, code));
      }
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label synced for ${widget.school}')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Sync failed. Select a complete $label ${psp ? "XLS" : "JSON"} student report up to 24 MB.'),
        ));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> back() async {
    if (busy) return;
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
            if (!psp)
              IconButton(
                tooltip: 'Open UDISE+ in browser tab',
                icon: const Icon(Icons.open_in_browser),
                onPressed: busy ? null : openBrowserTab,
              ),
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh),
              onPressed: () => browser?.reload(),
            ),
            IconButton(
              tooltip: 'Close portal',
              icon: const Icon(Icons.close),
              onPressed: busy ? null : () => Navigator.pop(context),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: busy
              ? const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())
              : Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  children: [
                    if (!psp && _syncStatus.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: Text(_syncStatus),
                        onPressed: () {
                          _document++;
                          _poll?.cancel();
                          browser?.evaluateJavascript(source: 'window.cancelUdiseRoster?.()');
                          setState(() => _syncStatus = '');
                        },
                      ),
                    if (!psp && widget.windowId == null)
                      TextButton.icon(
                        onPressed: toggleWindows,
                        icon: Icon(sameTab ? Icons.tab : Icons.open_in_new),
                        label: Text(sameTab ? 'Same tab' : 'Popups'),
                      ),
                    if (!psp && studentEditingEnabled)
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.person_outline),
                        label: const Text('Sync Edit Profile'),
                        onPressed: syncProfile,
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.file_open_outlined),
                      label: Text(psp ? 'Sync XLS file' : 'Sync JSON file'),
                      onPressed: () => sync(pickReport),
                    ),
                    if (!psp)
                      TextButton.icon(
                        icon: const Icon(Icons.sync),
                        label: const Text('Sync open JSON'),
                        onPressed: () => sync(currentJson),
                      ),
                  ],
                ),
        ),
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InAppWebView(
                windowId: widget.windowId,
                initialUserScripts: psp ? null : UnmodifiableListView<UserScript>([
                  UserScript(
                    source: rosterScript(widget.profile['udiseCode'].toString().trim()),
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                    forMainFrameOnly: true,
                  ),
                  if (studentEditingEnabled) UserScript(
                    source: udiseProfileScript,
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                    forMainFrameOnly: true,
                  ),
                ]),
                initialUrlRequest: widget.windowId == null
                    ? URLRequest(url: WebUri(portal.login.toString()))
                    : null,
                initialSettings: InAppWebViewSettings(
                  incognito: widget.windowId == null,
                  javaScriptCanOpenWindowsAutomatically: !psp,
                  domStorageEnabled: true,
                  supportMultipleWindows: !psp && !sameTab,
                  useOnDownloadStart: true,
                  useShouldOverrideUrlLoading: true,
                  useWideViewPort: true,
                  loadWithOverviewMode: true,
                  supportZoom: true,
                  builtInZoomControls: true,
                  displayZoomControls: false,
                  allowFileAccess: false,
                  allowContentAccess: false,
                ),
                onCreateWindow: (controller, action) async {
                  final target = action.request.url;
                  if (psp || busy || !mounted) return false;
                  if (target != null && target.toString().isNotEmpty &&
                      !portal.allowsNavigation(target, child: true) &&
                      portal.secureRedirect(target) == null) {
                    blocked(target);
                    return false;
                  }
                  final opener = await controller.getUrl();
                  if (!context.mounted || !portal.allows(opener) ||
                      ModalRoute.of(context)?.isCurrent != true) {
                    return false;
                  }
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _PortalPage(
                      portal: portal,
                      profile: widget.profile,
                      windowId: action.windowId,
                    ),
                  ));
                  return true;
                },
                onCloseWindow: (_) {
                  if (mounted && !busy && ModalRoute.of(context)?.isCurrent == true) {
                    Navigator.pop(context);
                  }
                },
                onDownloadStartRequest: (_, request) => sync(() => readDownload(request)),
                onWebViewCreated: (controller) => browser = controller,
                shouldOverrideUrlLoading: (controller, action) async {
                  final target = action.request.url;
                  if (!action.isForMainFrame || portal.allowsNavigation(target,
                      child: sameTab || widget.windowId != null)) {
                    return NavigationActionPolicy.ALLOW;
                  }
                  final secure = portal.secureRedirect(target);
                  if (secure != null && (action.request.method ?? 'GET') == 'GET') {
                    await controller.loadUrl(
                      urlRequest: URLRequest(url: WebUri(secure.toString())),
                    );
                  } else {
                    blocked(target);
                  }
                  return NavigationActionPolicy.CANCEL;
                },
                onLoadStart: (controller, url) {
                  _document++;
                  _syncStatus = '';
                  _watchRoster(controller);
                  if (!mounted) return;
                  if (!portal.allowsNavigation(url, child: sameTab || widget.windowId != null)) {
                    controller.stopLoading();
                    blocked(url);
                    showError();
                    return;
                  }
                  setState(() {
                    failed = false;
                    host = url!.host.isEmpty ? portal.domain : url.host;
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
