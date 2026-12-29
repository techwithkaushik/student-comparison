import 'display_fields.dart';

const _order = {
  'General': [
    'studentName','gender','dob','studentCodeNat','motherName','fatherName',
    'guardianName','uuid','nameAsUuid','address','pincode','primaryMobile',
    'secondaryMobile','email','motherTongueDesc','socialCategoryDesc','socCatId',
    'minorityGroup','isBplYN','aayBplYN','ewsYN','cwsnYN','impairmentPercent',
    'bloodGroupDesc',
  ],
  'Enrollment': [
    'admnNumber','admnStartDate','rollNumber','moiDesc','languageGroup',
    'foreignSubGroup','mandatorySubjectGroup','optionalSubGroup','curricularSubGroup',
    'academicStream','enrStatusPY','classPY','isRteAvailable','rteAmount',
    'examResultPy','examMarksPy','attendancePy',
  ],
  'Facility': [
    'facilityYn','facProvidedCwsnYn','olympdsNlc','nccYn','nssYn','scoutsYn',
    'heightInCm','weightInKg','distanceFrmSchool','parentEducation',
  ],
};

const _labels = {
  'minorityGroup':'Minority Group', 'impairmentPercent':'Disability (%)',
  'aayBplYN':'AAY beneficiary', 'ewsYN':'EWS / Disadvantaged group',
  'admnNumber':'Admission number in present school',
  'admnStartDate':'Admission date in present school',
  'languageGroup':'Languages studied', 'foreignSubGroup':'Foreign language',
  'mandatorySubjectGroup':'Mandatory / general subjects',
  'optionalSubGroup':'Additional subjects', 'curricularSubGroup':'Co-curricular subjects',
  'enrStatusPY':'Previous academic year schooling',
  'isRteAvailable':'Admitted under Section 12C of RTE Act',
  'rteAmount':'Amount claimed for RTE (₹)',
  'examResultPy':'Previous class exam result','examMarksPy':'Previous year marks (%)',
  'attendancePy':'Previous year attendance (days)',
  'facProvidedCwsnYn':'Facilities provided for CWSN',
  'olympdsNlc':'State / national competitions or Olympiads',
  'nccYn':'NCC','nssYn':'NSS','scoutsYn':'Scouts and Guides',
  'distanceFrmSchool':'Distance to school','parentEducation':'Highest parent / guardian education',
};

String udiseLabel(String key) => _labels[key] ?? displayLabel(key);

/// Presentation only. Keep the original values for matching, printing and fees.
Map<String,String> udiseDetails(Map<String,dynamic> source) {
  final fields = visibleFields(source);
  final flat = <String,dynamic>{
    for (final section in ['general','enrollment','facility'])
      if (source[section] is Map<String,dynamic>)
        ...(source[section] as Map<String,dynamic>),
    ...source,
  };
  fields.removeWhere((k,v) =>
      const {'gpStatus','epStatus','fpStatus','rteQuestion'}.contains(k) ||
      (v == '0' && (k == 'academicCourse' || RegExp(r'^subject\d+$').hasMatch(k))));
  for (final key in ['motherTongueDesc','bloodGroupDesc','moiDesc']) {
    final value = flat[key];
    if (value is String && value.trim().isNotEmpty) fields[key] = value.trim();
  }
  if (flat['formStatus'] != null && source['enrollment'] is Map && source['facility'] is Map) {
    for (final key in ['guardianName','secondaryMobile','email','rollNumber',
        'foreignSubGroup','optionalSubGroup']) {
      if (flat[key] == null) fields[key] = 'NA';
    }
  }
  if ('${flat['minorityId']}' == '7') fields['minorityGroup'] = '7-NA';
  for (final key in ['facilityYn','facProvidedCwsnYn','aayBplYN']) {
    if ('${flat[key]}' == '9') fields[key] = 'NA';
  }
  if (flat['moiId'] is num || flat['moiId'] is String) {
    final id = flat['moiId'].toString();
    fields.putIfAbsent('moiDesc', () => id == '19' ? '19-English' : 'Code $id');
  }
  if (fields['academicStream'] == '0') fields['academicStream'] = 'NA';
  if (fields['isRteAvailable'] == 'NO' && num.tryParse(fields['rteAmount'] ?? '') == 0) {
    fields['rteAmount'] = 'NA';
  }
  final results = flat['previousClassExamResult'];
  final result = results is Map ? results[fields['examResultPy']] : null;
  if (result is String && result.isNotEmpty) fields['examResultPy'] = result;

  // Only expand combinations identified in the portal. Preserve other codes.
  const codes = {
    'languageGroup': {'1005':'English, Hindi, Sanskrit'},
    'mandatorySubjectGroup': {'401, 402, 404':'Mathematics, Science, Social Science'},
    'curricularSubGroup': {'418, 420':'Work Education, Physical and Health Education'},
    'enrStatusPY': {'1':'Studied at current/same school'},
    'distanceFrmSchool': {'2':'Between 1–3 km'},
    'parentEducation': {'1':'Primary'},
    'olympdsNlc': {'1':'YES','2':'NO'},
  };
  for (final entry in codes.entries) {
    final value = fields[entry.key];
    if (value == null) continue;
    fields[entry.key] = entry.value[value] ??
        (RegExp(r'^[\d, ]+$').hasMatch(value) ? 'Code $value' : value);
  }
  return fields;
}

Map<String,List<String>> udiseGroups(Map<String,String> fields, Map<String,dynamic> source) {
  final remaining = Map.of(fields);
  final groups = {
    for (final entry in _order.entries)
      entry.key: [for (final key in entry.value) if (remaining.remove(key) != null) key],
  };
  detailGroups(remaining, source).forEach((name, keys) => groups[name]!.addAll(keys));
  groups.removeWhere((_,keys) => keys.isEmpty);
  return groups;
}
