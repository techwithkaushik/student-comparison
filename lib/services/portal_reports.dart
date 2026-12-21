import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

const maxReportSize = 24 * 1024 * 1024;

Future<Uint8List> downloadReportBytes(Uri url, String cookies, String? agent) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..userAgent = agent;
  try {
    final request = await client.getUrl(url);
    // Never forward session cookies to a redirect target.
    request.followRedirects = false;
    if (cookies.isNotEmpty) request.headers.set(HttpHeaders.cookieHeader, cookies);
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw const FormatException('Download failed');
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      if (bytes.length + chunk.length > maxReportSize) {
        throw const FormatException('Report too large');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  } finally {
    client.close(force: true);
  }
}

List<Map<String, dynamic>> udiseStudents(Uint8List bytes, String code) {
  dynamic data = jsonDecode(utf8.decode(bytes));
  final ids = <String>{};
  final pens = <String>{};
  void checkSchool(Map row) {
    for (final key in ['schoolUdiseCode', 'udiseCode']) {
      final value = row[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value != code) {
        throw const FormatException('Wrong school');
      }
    }
  }

  for (var depth = 0; depth < 3 && data is Map; depth++) {
    checkSchool(data);
    final total = int.tryParse('${data['totalPages']}');
    if ((total ?? 1) > 1 || data['hasNext'] == true) {
      throw const FormatException('Partial report');
    }
    data = data['data'] ?? data['result'] ?? data['content'];
  }
  if (data is! List || data.isEmpty) throw const FormatException('No students');
  final rows = <Map<String, dynamic>>[];
  for (final row in data) {
    if (row is! Map<String, dynamic>) throw const FormatException('Invalid student');
    checkSchool(row);
    final id = row['studentId']?.toString().trim() ?? '';
    final pen = row['studentCodeNat']?.toString().trim() ?? '';
    if (id.isEmpty || !ids.add(id) || (pen.isNotEmpty && !pens.add(pen)) ||
        (row['studentName']?.toString().trim() ?? '').isEmpty) {
      throw const FormatException('Missing or duplicate student');
    }
    rows.add(row);
  }
  return rows;
}

Future<File> pspReportFile(String profileId) async {
  final root = await getApplicationSupportDirectory();
  final key = base64Url.encode(utf8.encode(profileId));
  return File('${root.path}/psp_$key.xls');
}

Future<void> savePspReport(String profileId, Uint8List bytes) async {
  final file = await pspReportFile(profileId);
  final pending = File('${file.path}.part');
  try {
    await pending.writeAsBytes(bytes, flush: true);
    await pending.rename(file.path);
  } finally {
    if (await pending.exists()) await pending.delete();
  }
}
