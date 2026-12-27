import 'dart:typed_data';

/// Downloads and validates one PSP Student Entry Report before replacing the
/// active school's local PSP snapshot.
///
/// The downloader and parser are injected so Android's authenticated portal
/// transport and the project's native C++ XLS parser can be connected without
/// allowing either step to write to SQLite.
class PspSyncService {
  PspSyncService({
    required Future<Uint8List> Function() downloadReport,
    required Future<List<Map<String, dynamic>>> Function(Uint8List report)
        parseReport,
    required Future<void> Function(List<Map<String, dynamic>> rows)
        replaceRows,
  })  : _downloadReport = downloadReport,
        _parseReport = parseReport,
        _replaceRows = replaceRows;

  final Future<Uint8List> Function() _downloadReport;
  final Future<List<Map<String, dynamic>>> Function(Uint8List report)
      _parseReport;
  final Future<void> Function(List<Map<String, dynamic>> rows) _replaceRows;

  /// Returns the number of validated students committed to SQLite.
  ///
  /// No database callback is invoked when download, parsing, or validation
  /// fails. The database implementation is responsible for the atomic
  /// transaction used by [replaceRows].
  Future<int> sync() async {
    final report = await _downloadReport();
    if (report.isEmpty) {
      throw const PspSyncException('PSP report download returned an empty file.');
    }

    final rows = await _parseReport(report);
    final validatedRows = _validateRows(rows);

    await _replaceRows(validatedRows);
    return validatedRows.length;
  }

  static List<Map<String, dynamic>> _validateRows(
    List<Map<String, dynamic>> rows,
  ) {
    if (rows.isEmpty) {
      throw const PspSyncException(
        'PSP report contains no student rows; existing data was not changed.',
      );
    }

    final seenNicIds = <String>{};
    final validated = <Map<String, dynamic>>[];

    for (var index = 0; index < rows.length; index++) {
      final row = Map<String, dynamic>.from(rows[index]);
      final nicId = row['Student NIC ID']?.toString().trim() ?? '';

      if (nicId.isEmpty) {
        throw PspSyncException(
          'PSP report row ${index + 1} has no Student NIC ID; '
          'existing data was not changed.',
        );
      }
      if (!seenNicIds.add(nicId)) {
        throw PspSyncException(
          'PSP report contains duplicate Student NIC ID "$nicId"; '
          'existing data was not changed.',
        );
      }

      validated.add(row);
    }

    return List<Map<String, dynamic>>.unmodifiable(validated);
  }
}

/// A safe-to-display error from the PSP report sync pipeline.
class PspSyncException implements Exception {
  const PspSyncException(this.message);

  final String message;

  @override
  String toString() => message;
}
