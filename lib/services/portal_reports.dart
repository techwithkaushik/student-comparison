import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'udise_roster.dart';

List<Map<String, dynamic>> udiseStudents(Uint8List bytes, String code,
    {Map<String, dynamic>? schoolDetails}) {
  dynamic data = jsonDecode(utf8.decode(bytes));
  if (data is Map && data['format'] == 'udise-school-v1') {
    final school = data['schoolProfile'];
    final sections = data['sections'];
    final records = data['data'];
    if (school is! Map || school['udiseSchCode'] != code ||
        school['yearId'] != 13 || data['session'] != '2026-27' ||
        school['sessionStartDate'] != '01/04/2026' ||
        school['sessionEndDate'] != '31/03/2027' ||
        school['schoolId'] == null || records is! List ||
        sections is! List || records.isEmpty ||
        records.length != data['count']) {
      throw const FormatException('Check the school, year and report count.');
    }
    final counts = <String,int>{};
    String group(Map row) => "${row['classId']}/${row['sectionId']}";
    for (final section in sections) {
      if (section is! Map || section['schoolId'] != school['schoolId'] ||
          section['totalEnrolment'] is! int || section['totalEnrolment'] < 0 ||
          counts.containsKey(group(section))) {
        throw const FormatException('Invalid section summary');
      }
      counts[group(section)] = section['totalEnrolment'] as int;
    }
    final converted = <Map<String, dynamic>>[];
    for (final item in records) {
      if (item is! Map<String, dynamic>) throw const FormatException('Invalid student');
      final row = rosterStudent(item, code);
      final key = group(item['list'] as Map);
      if (row['schoolId'] != school['schoolId'] || (counts[key] ?? 0) < 1) {
        throw const FormatException('School or section mismatch');
      }
      counts[key] = counts[key]! - 1;
      converted.add(row);
    }
    if (counts.values.any((count) => count != 0)) {
      throw const FormatException('Incomplete school report');
    }
    schoolDetails?.addAll({
      for (final entry in school.entries)
        if (entry.value is String || entry.value is num || entry.value is bool)
          entry.key.toString(): entry.value,
      'session': data['session'],
    });
    data = converted;
  }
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
