import 'dart:typed_data';

import '../services/psp_sync_service.dart';
import 'database.dart';

/// PSP data access for the currently selected school profile.
class PspRepository {
  final AppDatabase _database;

  PspRepository({
    AppDatabase? database,
  }) : _database = database ?? AppDatabase.instance;

  Future<void> replaceImport(List<Map<String, dynamic>> rows) {
    return _database.replacePspRows(rows);
  }

  Future<int> count() {
    return _database.pspCount();
  }

  /// Explicitly syncs one freshly downloaded PSP report.
  ///
  /// The caller must provide the authenticated portal downloader and the
  /// native C++ XLS-to-JSON parser. This method never downloads implicitly
  /// during edits or comparison rendering.
  Future<int> syncReport({
    required Future<Uint8List> Function() downloadReport,
    required Future<List<Map<String, dynamic>>> Function(Uint8List report)
        parseWithNativeCpp,
  }) {
    final sync = PspSyncService(
      downloadReport: downloadReport,
      parseReport: parseWithNativeCpp,
      replaceRows: _database.replacePspRows,
    );
    return sync.sync();
  }
}
