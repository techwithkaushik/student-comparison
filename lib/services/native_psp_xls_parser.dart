import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Dart adapter for the Android C++ PSP HTML-table XLS parser.
///
/// This class only parses bytes supplied by an explicit sync operation. It
/// does not download portal data and never writes to SQLite.
class NativePspXlsParser {
  NativePspXlsParser({
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('student_comparison/psp_parser');

  final MethodChannel _channel;

  Future<List<Map<String, dynamic>>> parseReport(Uint8List report) async {
    if (report.isEmpty) {
      throw const FormatException('PSP report is empty.');
    }

    final jsonText = await _channel.invokeMethod<String>(
      'parsePspXlsToJson',
      report,
    );
    if (jsonText == null || jsonText.trim().isEmpty) {
      throw const FormatException('Native PSP parser returned an empty response.');
    }

    final decoded = jsonDecode(jsonText);
    if (decoded is! List) {
      throw const FormatException('Native PSP parser response must be a JSON array.');
    }

    final rows = <Map<String, dynamic>>[];
    for (var index = 0; index < decoded.length; index++) {
      final row = decoded[index];
      if (row is! Map) {
        throw FormatException(
          'Native PSP parser row ${index + 1} is not a JSON object.',
        );
      }
      rows.add(Map<String, dynamic>.from(row));
    }
    return rows;
  }
}
