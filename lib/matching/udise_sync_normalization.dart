import 'normalizers.dart';

/// Normalize only report values. Keep IDs intact (including leading zeros)
/// and retain the types of boolean, numeric and structured portal fields.
Map<String, dynamic> normalizeSyncedUdise(Map<String, dynamic> input) {
  final row = _cleanMap(input);
  for (final key in ['studentName', 'nameAsUuid', 'fatherName', 'motherName',
    'classDesc', 'sectionDesc', 'statusDesc', 'apaarIdStatusDesc']) {
    if (row.containsKey(key)) row[key] = norm(row[key]);
  }
  if (row.containsKey('gender')) row['gender'] = genderNorm(row['gender']);
  if (row.containsKey('classId')) row['classId'] = classCanon(row['classId']);
  if (row.containsKey('primaryMobile')) {
    row['primaryMobile'] = digits(row['primaryMobile']);
  }
  if (row.containsKey('uuid')) {
    final value = last4(row['uuid']);
    if (value.length == 4 && value != '9999') {
      row['uuid'] = value;
    } else {
      row.remove('uuid');
    }
  }
  final category = socialCatNorm(row['socialCategoryDesc'] ?? row['socCatId']);
  final religion = religionNorm(row['minorityDesc'] ?? row['minorityId']);
  if (category.isNotEmpty) row['socialCategoryDesc'] = category;
  if (religion.isNotEmpty) {
    row['minorityDesc'] = religion;
  } else if (row.containsKey('minorityDesc')) {
    // An explicit NA must not become a religion through the numeric fallback.
    if (RegExp(r'^7\s*[-–:]\s*NA$', caseSensitive:false).hasMatch(clean(row['minorityDesc']))) {
      row['minorityId'] = 7;
    }
    row['minorityDesc'] = 'NA';
  }
  return row;
}

Map<String, dynamic> _cleanMap(Map<String, dynamic> values) {
  final result = <String, dynamic>{};
  for (final entry in values.entries) {
    final key = entry.key;
    final value = entry.value;
    if (value == null || (value is String && value.trim().isEmpty)) continue;
    if (key == 'dob' || key == 'admnStartDate') {
      result[key] = normalizeDob(value);
    } else if (const {'studentCodeNat', 'admnNumber', 'rollNumber', 'apaarId'}.contains(key)) {
      result[key] = clean(value);
    } else {
      result[key] = _cleanValue(value);
    }
  }
  return result;
}

dynamic _cleanValue(dynamic value) {
  if (value is Map<String, dynamic>) return _cleanMap(value);
  if (value is List) return value.map(_cleanValue).toList(growable: false);
  if (value is String) return value.trim().replaceAll(RegExp(r'\s+'), ' ');
  return value;
}

/// Merge within one verified school/year. Missing fields in a later response
/// must not discard an admission number or the rest of an earlier section.
Map<String, dynamic> mergeSyncedUdise(
    Map<String, dynamic> previous, Map<String, dynamic> incoming) {
  final result = normalizeSyncedUdise(previous);
  final next = normalizeSyncedUdise(incoming);
  for (final entry in next.entries) {
    final old = result[entry.key];
    final value = entry.value;
    if (old is Map<String, dynamic> && value is Map<String, dynamic>) {
      result[entry.key] = <String, dynamic>{...old, ...value};
    } else {
      result[entry.key] = value;
    }
  }
  return result;
}
