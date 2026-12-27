import '../../database/database.dart';

class ComparisonRepository {
  final AppDatabase _database;

  ComparisonRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  Future<List<Map<String, dynamic>>> loadPspRows() =>
      _database.loadPspRows();

  Future<List<Map<String, dynamic>>> loadUdiseRows() =>
      _database.loadUdiseRows();

  Future<Map<String,Set<String>>> ignoredFields() => _database.ignoredFields();

  Future<void> saveIgnored(String pair,Set<String> reasons) =>
      _database.saveIgnored(pair,reasons);

  Future<void> replacePspRows(List<Map<String, dynamic>> rows) =>
      _database.replacePspRows(rows);

  Future<void> replaceUdiseRows(List<Map<String, dynamic>> rows) =>
      _database.replaceUdiseRows(rows);

  Future<void> importUdiseReport(List<Map<String, dynamic>> rows,
      Map<String, dynamic> schoolDetails) =>
      _database.replaceUdiseRows(rows, schoolDetails: schoolDetails);

  Future<int> importLegacyRemarks(List<int> bytes) =>
      _database.importLegacyRemarksBytes(bytes);

  Future<List<Map<String, dynamic>>> getAllRemarks() =>
      _database.getAllRemarks();

  Future<void> saveRemark({
    required String remark,
    String? pspNic,
    String? udisePen,
  }) =>
      _database.saveRemark(
        remark: remark,
        pspNic: pspNic,
        udisePen: udisePen,
      );

  Future<void> deleteRemark({
    String? pspNic,
    String? udisePen,
  }) =>
      _database.deleteRemark(
        pspNic: pspNic,
        udisePen: udisePen,
      );
}
