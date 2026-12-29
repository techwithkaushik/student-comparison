import '../matching/udise_sync_normalization.dart';
import 'udise_profile.dart';

Map<String, dynamic> rosterStudent(Map<String, dynamic> item, String code) {
  final list = item['list'] as Map<String, dynamic>;
  final general = item['general'] as Map<String, dynamic>;
  final enrollment = item['enrollment'] as Map<String, dynamic>;
  final facility = item['facility'] as Map<String, dynamic>;
  if ('${general['yearId']}' != '13' || list['schoolId'] == null ||
      !enrollment.containsKey('admnNumber') || !facility.containsKey('facilityYn')) {
    throw const FormatException('Incomplete profile');
  }
  for (final part in [list, general, enrollment, facility]) {
    if ('${part['studentId']}' != '${list['studentId']}' ||
        '${part['schoolId']}' != '${list['schoolId']}' ||
        (part['yearId'] != null && '${part['yearId']}' != '13')) {
      throw const FormatException('Profile mismatch');
    }
  }
  final base = studentProfile(list, code);
  final detail = studentProfile(general, code);
  if (detail['studentCodeNat'] != null &&
      '${detail['studentCodeNat']}' != '${base['studentCodeNat']}') {
    throw const FormatException('PEN mismatch');
  }
  return normalizeSyncedUdise({
    ...base, ...detail, 'yearId': 13, 'schoolId': list['schoolId'],
    'schoolUdiseCode': code,
    for (final key in ['admnNumber','rollNumber','admnStartDate','moiId','classPY',
      'examResultPy','examMarksPy','attendancePy','academicStream','academicCourse'])
      if (enrollment[key] != null && enrollment[key].toString().trim().isNotEmpty)
        key: enrollment[key],
    'facilityYn': facility['facilityYn'],
    'enrollment': enrollment,
    'facility': facility,
    for (final key in ['gpStatus','epStatus','fpStatus'])
      if ((general[key] ?? list[key]) != null) key: general[key] ?? list[key],
    for (final key in ['sectionId', 'sectionDesc', 'formStatus', 'statusDesc'])
      if ((general[key] ?? list[key]) != null)
        key: (general[key]?.toString().trim().isNotEmpty ?? false) ? general[key] : list[key],
  });
}
