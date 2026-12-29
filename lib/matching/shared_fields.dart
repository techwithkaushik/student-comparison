import 'models.dart';
import 'normalizers.dart';

/// Additional report checks run only after the existing engine picks a pair.
class SharedField {
  final String label;
  final String pspKey;
  final String udiseKey;
  final String psp;
  final String udise;
  final bool mismatch;

  const SharedField(this.label, this.pspKey, this.udiseKey, this.psp,
      this.udise, this.mismatch);

  String get reason => 'FIELD_${fieldKey(label).toUpperCase()}_MISMATCH';
}

String fieldKey(String value) => value.toLowerCase().replaceAll(
    RegExp('[^a-z0-9]'), '');

bool isSharedReason(String value) =>
    value.startsWith('FIELD_') && (value.endsWith('_MISMATCH') || value.endsWith('_MISSING'));

bool hasReportMismatch(ComparisonRow row) =>
    row.type == MatchType.mismatch ||
    row.diffs.contains('MOBILE_MISMATCH') ||
    row.diffs.contains('AADHAAR_MISMATCH') ||
    row.diffs.any(isSharedReason);

// Keep source-system IDs separate. A PSP NIC is neither a PEN nor studentId.
const _skip = {
  'studentnicid','nicid','studentid','schoolid','id','serialno','sno',
  'studentname','fathername','mothername','dob','dateofbirth','gender',
  'studyinginclass','classid','classdesc','mobilenumber','primarymobile',
  'socialcategory','socialcategorydesc','soccatid','religion','minoritydesc',
  'minorityid','uuid','aadhaarnumber','aadharnumber','nameasuuid',
  'password','token','sessionid','yearid','acyearid','sectionid',
};

const _aliases = <String, List<String>>{
  'admnNumber': ['SR No.', 'SR', 'S.R. Number', 'SR No (Admission No)', 'Scholar No.', 'SR Number', 'Scholar No', 'Scholar Register No',
    'Admission No', 'Admission Number', 'Admission SR No', 'Admission Serial Number'],
  'admnStartDate': ['Admission Date','Date of Admission','Date of Admission in School','Admission Date in School','DOA','Admission Dt','Date of First Admission'],
  'rollNumber': ['Roll No','Class Roll No'],
  'sectionDesc': ['Section','Class Section','Section Name'],
  'studentCodeNat': ['PEN','PEN No','PEN Number','Student PEN','National Student Code'],
  'apaarId': ['APAAR','APAAR ID No','APAAR Number'],
  'isRteAvailable': ['Getting Free Education','RTE','RTE Status','RTE Student','Is RTE'],
  'rteAmount': ['RTE Amount'],
  'schoolUdiseCode': ['UDISE Code','School UDISE Code','UDISE School Code','UDISE No','schUdiseCode'],
  'guardianName': ['Guardian','Name of Guardian'],
  'address': ['Student Address','Residential Address','Permanent Address'],
  'pincode': ['PIN','Postal Code','Address Pin Code'],
  'secondaryMobile': ['Alternate Mobile Number','Secondary Mobile Number','Other Mobile No'],
  'email': ['Email ID','Student Email'],
  'isBplYN': ['BPL','Is BPL','BPL Status'],
  'ewsYN': ['EWS','EWS Status'],
  'cwsnYN': ['CWSN','Is CWSN','Children With Special Needs'],
  'bloodGroupDesc': ['Blood Group','Blood Group Name'],
  'motherTongueDesc': ['Mother Tongue','Mother Tongue Name'],
  'moiDesc': ['Medium','Medium of Instruction','School Medium'],
  'moiId': ['Medium ID','Medium of Instruction ID'],
  'classPY': ['Previous Class','Previous Year Class','Last Year Class'],
  'attendancePy': ['Previous Year Attendance','Last Year Attendance'],
  'examMarksPy': ['Previous Year Marks','Last Year Marks'],
  'examResultPy': ['Previous Year Result','Previous Class Exam Result'],
  'heightInCm': ['Height (cm)'],
  'weightInKg': ['Weight (kg)'],
  'distanceFrmSchool': ['Distance From School'],
  'impairmentPercent': ['Disability Percentage','Disability Percent'],
  'isRepeater': ['Repeater','Repeater Status'],
  'scholarshipAmount': ['Scholarship Amount'],
};

final _names = <String,String>{
  for (final entry in _aliases.entries)
    for (final key in [entry.key,...entry.value]) fieldKey(key):entry.key,
};

String _canonical(String key) => _names[fieldKey(key)] ?? fieldKey(key);

// Keep the PSP answer for display. Only the participation check groups
// explicit Not Applicable with No. An unanswered question stays missing.
const freeEducationNA = 'Not Applicable';

String educationAnswer(dynamic raw) {
  final text = clean(raw);
  if (text.isEmpty) return '';
  switch (fieldKey(text)) {
    case 'yes': case 'y': case 'true': case '1': case 'rte':
      return 'YES';
    case 'no': case 'n': case 'false': case '0': case '2': case 'nonrte':
      return 'NO';
    case 'notapplicable': case 'notaplicable': case 'na':
      return freeEducationNA;
    case '9':
      return 'Code 9';
    default:
      return '';
  }
}

bool _different(String key, String a, String b) {
  if (key == 'motherTongueDesc') return !languagePresent(a,b);
  if (key == 'isRteAvailable') {
    if (a == 'Code 9' || b == 'Code 9') return true;
    return (a == 'YES') != (b == 'YES');
  }
  return a != b;
}

String _compareValue(String key, String text) {
  if (key == 'isRteAvailable') return educationAnswer(text);
  final value = norm(text);
  if (const {'NA','N/A','NULL','-','—',''}.contains(value)) return '';
  if (key == 'admnStartDate' || key.toLowerCase().endsWith('date')) {
    return normalizeDob(value);
  }
  if (key == 'admnNumber' || key == 'rollNumber') {
    return value.replaceFirst(RegExp(r'\.0+$'), '').replaceAll(RegExp(r'\s+'), '');
  }
  if (key == 'bloodGroupDesc' && value.startsWith('UNDER INVESTIGATION')) return '';
  if (key == 'motherTongueDesc') return norm(portalLabel(value));
  if (key == 'moiDesc') {
    return norm(portalLabel(value).split(' - ').last);
  }
  if (key == 'classPY') return classCanon(value);
  if (key == 'secondaryMobile') return digits(value);
  if (key == 'isRepeater' ||
      key.toLowerCase().endsWith('yn')) {
    if (const {'YES','Y','TRUE','1','RTE'}.contains(value)) return 'YES';
    if (const {'NO','N','FALSE','0','2','NON-RTE','NON RTE'}.contains(value)) return 'NO';
    return '';
  }
  if (const {'heightInCm','weightInKg','attendancePy','examMarksPy',
      'scholarshipAmount','rteAmount','impairmentPercent'}.contains(key)) {
    return num.tryParse(value)?.toDouble().toString() ?? value;
  }
  return value;
}

Iterable<SharedField> sharedFields(PspStudent p, UdiseStudent u) sync* {
  final candidates = <String,MapEntry<String,String>>{};
  void index(Map data) {
    for (final entry in data.entries) {
      final key = entry.key.toString();
      final value = entry.value;
      if (value == null || value is Map || value is List || clean(value).isEmpty) continue;
      final alias = _canonical(key);
      if (alias.isEmpty || _skip.contains(fieldKey(key))) continue;
      candidates.putIfAbsent(alias, () => MapEntry(key,clean(value)));
    }
  }
  // Prefer the enrollment details over placeholders in a list response.
  final enrollment = u.raw['enrollment'];
  if (enrollment is Map) {
    index({for (final key in headerKeys) key: enrollment[key]});
  }
  index(u.raw);
  for (final section in ['general','enrollment','facility']) {
    final nested = u.raw[section];
    if (nested is Map) index(nested);
  }
  if (u.studentCodeNat.isNotEmpty && u.studentCodeNat != 'NA') {
    candidates.putIfAbsent('studentCodeNat', () => MapEntry('studentCodeNat',u.studentCodeNat));
  }
  final seen = <String>{};
  for (final entry in {...p.raw, if (p.srNo.isNotEmpty) 'SR No.':p.srNo}.entries) {
    if (entry.value is Map || entry.value is List) continue;
    final key = _canonical(entry.key);
    final other = candidates[key];
    if (other == null || _skip.contains(fieldKey(entry.key))) continue;
    final a = _compareValue(key,clean(entry.value));
    final b = _compareValue(key,other.value);
    if (a.isEmpty || b.isEmpty || !seen.add(key)) continue;
    final label = _aliases[key]?.first ?? entry.key.trim();
    final formatted = key == 'admnStartDate' || key == 'isRteAvailable' ||
        key == 'isRepeater' || key.toLowerCase().endsWith('yn');
    yield SharedField(label,entry.key,other.key,
        formatted ? a : clean(entry.value),formatted ? b : other.value,
        _different(key,a,b));
  }
}

String sharedLabel(String reason) {
  if (reason == 'FIELD_RTEFEE_MISMATCH') return 'RTE fee';
  if (reason.endsWith('_MISSING')) {
    return '${sharedLabel(reason.replaceFirst('_MISSING','_MISMATCH'))} (missing)';
  }
  for (final names in _aliases.values) {
    if ('FIELD_${fieldKey(names.first).toUpperCase()}_MISMATCH' == reason) return names.first;
  }
  return reason.substring(6,reason.length-9);
}

bool languagePresent(String psp, String udise) {
  String words(String text) => norm(portalLabel(text))
      .replaceAll(RegExp(r'[^\p{L}\p{M}]+', unicode:true), ' ')
      .trim().replaceAll('हिन्दी','HINDI').replaceAll('हिंदी','HINDI');
  final wanted = words(psp);
  return wanted.isNotEmpty && ' ${words(udise)} '.contains(' $wanted ');
}

const headerKeys = ['admnNumber','isRteAvailable','admnStartDate'];

String canonicalField(String key) => _canonical(key);

class HeaderCheck {
  final String key, psp, udise;
  const HeaderCheck(this.key,this.psp,this.udise);
  String get label => _aliases[key]!.first;
  String get value => psp.isNotEmpty ? psp : (udise.isEmpty ? '—' : udise);
  bool get missing => psp.isEmpty || udise.isEmpty;
  String get reason => 'FIELD_${fieldKey(label).toUpperCase()}_${missing ? "MISSING" : "MISMATCH"}';
  bool get problem => missing || _different(key,psp,udise);

  String get rteBadge {
    if (value == 'YES') return 'RTE';
    if (value == 'NO' || value == freeEducationNA) return 'NON-RTE';
    return 'RTE —';
  }
}

List<HeaderCheck> headerChecks(ComparisonRow row) {
  final p = row.psp;
  final u = row.udise;
  final left = <String,String>{};
  final right = <String,String>{};
  void read(Map? raw, Map<String,String> target) {
    if (raw == null) return;
    for (final entry in raw.entries) {
      final key = _canonical(entry.key.toString());
      if (!headerKeys.contains(key)) continue;
      final value = _compareValue(key,clean(entry.value));
      if (value.isNotEmpty) target.putIfAbsent(key,()=>value);
    }
  }
  read(p?.raw,left);
  if (p != null) read({'SR No.':p.srNo},left);
  final nested = u?.raw['enrollment'];
  if (nested is Map) read(nested,right);
  read(u?.raw,right);
  return [for (final key in headerKeys) HeaderCheck(key,left[key] ?? '',right[key] ?? '')];
}

String udiseReligion(ComparisonRow row) {
  final u = row.udise;
  final desc = norm(u?.raw['minorityDesc']);
  if (row.psp?.religionNormValue == 'HINDU' && portalLabel(desc) == 'NA' &&
      (clean(u?.raw['minorityId']) == '7' || desc.startsWith('7'))) {
    return 'HINDU';
  }
  return u?.religionNormValue ?? '';
}

/// Report agreement is independent of the weighted evidence used to pair students.
class FieldAgreement {
  final int matched, total;
  const FieldAgreement(this.matched, this.total);

  String get percent {
    if (total == 0) return '—';
    if (matched == total) return '100%';
    return '${(100 * matched / total).round().clamp(0,99)}%';
  }

  String get summary => total == 0 ? 'No comparison' : '$percent · $matched/$total fields';
}

FieldAgreement fieldAgreement(ComparisonRow row, {
  Iterable<SharedField>? fields,
  List<HeaderCheck>? checks,
}) {
  final p = row.psp;
  final u = row.udise;
  if (p == null || u == null) return const FieldAgreement(0,0);
  final active = row.issues.difference(row.ignored);
  final reasons = <String>{...active};
  void include(String field, String left, String right) {
    if (left.isNotEmpty && right.isNotEmpty) reasons.add('${field}_MISMATCH');
  }

  include('NAME',p.nameNorm,u.nameNorm);
  include('DOB',p.dobNorm,u.dobNorm);
  include('CLASS',p.classCanonValue,u.classIdCanon.isEmpty ? u.classDescCanon : u.classIdCanon);
  include('FATHER',p.fatherNorm,u.fatherNorm);
  include('MOTHER',p.motherNorm,u.motherNorm);
  include('GENDER',p.genderNormValue,u.genderNormValue);
  include('MOBILE',p.mobileDigits,u.mobileDigits);
  include('CATEGORY',p.categoryNorm,u.categoryNorm);
  include('RELIGION',p.religionNormValue,u.religionNormValue);
  include('AADHAAR',p.aadhaarLast4,u.uuidLast4);
  for (final check in checks ?? headerChecks(row)) {
    reasons.add(check.reason);
    if (check.problem && !row.ignored.contains(check.reason)) active.add(check.reason);
  }
  for (final field in fields ?? sharedFields(p,u)) {
    if (!headerKeys.contains(canonicalField(field.udiseKey))) {
      reasons.add(field.reason);
    }
  }
  final fee = row.fee;
  if (fee != null && fee.expected != null) reasons.add(fee.reason);
  reasons.removeAll(row.ignored);
  return FieldAgreement(reasons.length - active.length, reasons.length);
}
