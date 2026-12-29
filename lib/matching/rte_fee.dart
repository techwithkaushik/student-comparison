import 'normalizers.dart';

/// Monetary amounts are stored and compared as integer paise.
int? feePaise(Object? raw) {
  final text = clean(raw).replaceFirst(RegExp(r'^₹\s*'), '');
  if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{2})*,\d{3}|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$').hasMatch(text)) {
    return null;
  }
  final parts = text.replaceAll(',', '').split('.');
  if (parts.first.length > 10) return null;
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

String feeText(int paise) {
  final rupees = paise ~/ 100;
  final fraction = paise % 100;
  return fraction == 0 ? '$rupees' : '$rupees.${fraction.toString().padLeft(2, '0')}';
}

class RteFee {
  final int grade;
  final int? expected;
  final int? actual;
  const RteFee(this.grade, this.expected, this.actual);

  static const mismatch = 'FIELD_RTEFEE_MISMATCH';
  static const missing = 'FIELD_RTEFEE_MISSING';
  String get reason => actual == null ? missing : mismatch;
  bool get problem => expected != null && expected != actual;
  String get schoolText => expected == null ? 'Not set' : '₹${feeText(expected!)}';
  String get udiseText => actual == null ? 'Missing' : '₹${feeText(actual!)}';

  static RteFee? fromStudent(Map<String,dynamic> raw, Map<String,int> fees) {
    final enrollment = raw['enrollment'];
    dynamic read(String key) => (enrollment is Map ? enrollment[key] : null) ?? raw[key];
    if (!const {'1','YES','Y','TRUE','RTE'}.contains(norm(read('isRteAvailable')))) return null;
    final grade = classNum(raw['classId']) ?? classNum(raw['classDesc']);
    if (grade == null || grade < 1 || grade > 8) return null;
    return RteFee(grade,fees['$grade'],feePaise(read('rteAmount')));
  }
}
