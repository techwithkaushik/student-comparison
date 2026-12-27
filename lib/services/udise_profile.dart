Map<String, dynamic> studentProfile(Map<String, dynamic> row, String code) {
  if (code.isEmpty) throw const FormatException('Missing school code');
  for (final key in ['schoolUdiseCode', 'udiseCode']) {
    final actual = row[key]?.toString().trim() ?? '';
    if (actual.isNotEmpty && actual != code) {
      throw const FormatException('This student belongs to another school.');
    }
  }
  final id = row['studentId'];
  if ((id is! int && id is! String) || id.toString().trim().isEmpty ||
      row['studentName'] is! String || (row['studentName'] as String).trim().isEmpty) {
    throw const FormatException('Invalid student profile.');
  }
  const fields = {
    'studentId', 'studentName', 'studentCodeNat', 'fatherName', 'motherName',
    'dob', 'gender', 'classId', 'classDesc', 'primaryMobile', 'socialCategoryDesc',
    'socCatId', 'minorityDesc', 'minorityId', 'uuidStatus', 'nameAsUuid', 'uuid',
    'apaarId', 'apaarIdStatus', 'apaarIdStatusDesc', 'admnNumber',
    'guardianName', 'address', 'pincode', 'secondaryMobile', 'email',
    'isBplYN', 'aayBplYN', 'ewsYN', 'cwsnYN', 'bloodGroupDesc',
    'motherTongueDesc', 'impairmentPercent', 'isRepeater', 'moiDesc',
  };
  final result = <String, dynamic>{};
  for (final key in fields) {
    final value = row[key];
    if ((value is String || value is num) && value.toString().trim().isNotEmpty) {
      result[key] = value is String ? value.trim() : value;
    }
  }
  final digits = result.remove('uuid')?.toString().replaceAll(RegExp(r'\D'), '') ?? '';
  if (digits.length >= 4) result['uuid'] = digits.substring(digits.length - 4);
  return result;
}
