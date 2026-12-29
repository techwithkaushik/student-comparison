import 'normalizers.dart';
import 'shared_fields.dart';

const _labels = {
  'studentname':'Student Name', 'fathername':'Father Name', 'mothername':'Mother Name',
  'guardianname':'Guardian Name', 'studentcodenat':'PEN', 'apaarid':'APAAR ID',
  'apaaridstatusdesc':'APAAR Status', 'admnnumber':'SR No.', 'srno':'SR No.',
  'admnstartdate':'Admission Date', 'admissiondate':'Admission Date', 'dateofadmission':'Admission Date',
  'dob':'DOB', 'classdesc':'Studying in Class', 'classid':'Studying in Class',
  'sectiondesc':'Section', 'primarymobile':'Mobile Number', 'secondarymobile':'Alternate Mobile',
  'uuid':'Aadhaar Number', 'aadharnumber':'Aadhaar Number', 'aadhaarnumber':'Aadhaar Number',
  'uuidstatus':'Aadhaar Status', 'nameasuuid':'Name on Aadhaar',
  'socialcategorydesc':'Social Category', 'soccatid':'Social Category',
  'minoritydesc':'Religion', 'minorityid':'Religion', 'mothertonguedesc':'Mother Tongue',
  'bloodgroupdesc':'Blood Group', 'isrteavailable':'RTE Status', 'rteamount':'RTE Fee',
  'isbplyn':'BPL', 'aaybplyn':'AAY BPL', 'ewsyn':'EWS', 'cwsnyn':'CWSN',
  'moidesc':'Medium of Instruction', 'schooludisecode':'UDISE Code', 'statusdesc':'Status',
  'rollnumber':'Roll No.', 'doa':'Admission Date', 'srnumber':'SR No.',
  'classpy':'Previous Class','attendancepy':'Previous Year Attendance','exammarkspy':'Previous Year Marks',
  'heightincm':'Height (cm)','weightinkg':'Weight (kg)','facilityyn':'Facilities Provided',
};
String displayLabel(String key) {
  final label = _labels[fieldKey(key)];
  if (label != null) return label;
  final words = key.replaceAll('_',' ').replaceAllMapped(
      RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}').trim();
  return words.isEmpty ? 'Other' : words[0].toUpperCase()+words.substring(1);
}

String displayValue(String key, dynamic v) {
  if (v == null || v is Map) return '';
  if (v is List) {
    return v.map((e)=>displayValue(key,e)).where((s)=>s.isNotEmpty).join(', ');
  }
  final k = fieldKey(key);
  final text = clean(v);
  if (text.isEmpty || text.startsWith('{') || text.startsWith('[')) return '';
  if (k == 'uuid' || ((k.contains('aadhar') || k.contains('aadhaar') || k.endsWith('uuid')) &&
      !k.contains('status') && !k.contains('name') && !k.contains('verified'))) {
    return maskedAadhaar(text);
  }
  if (k == 'uuidstatus') {
    return const {'0':'Not verified','1':'Verified','2':'Verification failed'}[text] ?? text;
  }
  if (const {'classdesc','classid','studyinginclass'}.contains(k)) return classCanon(text);
  if (k == 'gender') return genderNorm(text);
  if (k == 'dob' || k.endsWith('date') || k == 'dateofadmission') return normalizeDob(text);
  if (const {'socialcategory','socialcategorydesc','soccatid'}.contains(k)) return socialCatNorm(text);
  if (const {'minorityid','minoritydesc','religion'}.contains(k)) return religionNorm(text);
  if (k == 'bloodgroupdesc' && norm(text).startsWith('UNDER INVESTIGATION')) return 'Pending';
  if (k == 'mothertonguedesc' || k == 'moidesc') return portalLabel(text).split(' - ').last;
  if (canonicalField(key) == 'isRteAvailable') return educationAnswer(text);
  if (k.endsWith('yn') || k == 'isrepeater') {
    if (const {'YES','Y','1','TRUE','RTE'}.contains(norm(text))) return 'YES';
    if (const {'NO','N','2','0','FALSE','NON-RTE'}.contains(norm(text))) return 'NO';
    return '';
  }
  return text;
}

/// Flatten known sections once and never send nested JSON or internal IDs to the UI.
Map<String,String> visibleFields(Map<String,dynamic> raw) {
  final values = <String,String>{};
  final labels = <String>{};
  final flat = <String,dynamic>{...raw};
  for (final section in ['general','enrollment','facility']) {
    final data = raw[section];
    if (data is Map<String,dynamic>) {
      for (final entry in data.entries) {
        if (clean(flat[entry.key]).isEmpty) flat[entry.key]=entry.value;
      }
    }
  }
  const fallback = {'classId':'classDesc','socCatId':'socialCategoryDesc','minorityId':'minorityDesc'};
  for (final entry in flat.entries) {
    final key=entry.key;
    final k=fieldKey(key);
    if (const {'studentid','schoolid','yearid','acyearid','sectionid','formstatus',
        'apaaridstatus','moiid','centralscholarshipid','statespecificuuidtype'}.contains(k)) {
      continue;
    }
    if (fallback.containsKey(key) && clean(flat[fallback[key]]).isNotEmpty) continue;
    final value=displayValue(key,entry.value);
    if (value.isEmpty || !labels.add(fieldKey(displayLabel(key)))) continue;
    values[key]=value;
  }
  return values;
}

Map<String,List<String>> detailGroups(Map<String,String> values,Map<String,dynamic> raw) {
  final groups = <String,List<String>>{'General':[], 'Enrollment':[], 'Facility':[]};
  for (final key in values.keys) {
    final alias = canonicalField(key);
    bool nested(String section) => raw[section] is Map && (raw[section] as Map).containsKey(key);
    final facility = nested('facility') || const {
      'heightInCm','weightInKg','scholarshipAmount','distanceFrmSchool','facilityyn',
      'digitalcapableyn','parenteducation','facprovided','centralscholarshipyn',
      'statescholarshipyn','otherscholarshipyn','giftedchildrenyn','nccyn','nssyn','scoutsyn',
    }.contains(alias);
    final enrollment = nested('enrollment') || headerKeys.contains(alias) || const {
      'studyinginclass','classdesc','classid','sectionDesc','rollNumber','schoolUdiseCode',
      'moiDesc','moiId','rteAmount','classPY','attendancePy','examMarksPy','examResultPy',
      'isRepeater','academicstream','academiccourse','statusdesc','schoolname',
    }.contains(alias);
    groups[facility ? 'Facility' : enrollment ? 'Enrollment' : 'General']!.add(key);
  }
  groups.removeWhere((_,keys)=>keys.isEmpty);
  return groups;
}
