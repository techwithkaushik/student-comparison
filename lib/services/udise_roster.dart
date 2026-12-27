import 'dart:convert';

import '../matching/udise_sync_normalization.dart';
import 'udise_profile.dart';

// Runs only inside the authenticated, first-party school document.
// No passwords, cookies, authorization headers or request bodies cross the bridge.
String rosterScript(String code) => _source.replaceFirst(
    '__EXPECTED__', jsonEncode(RegExp(r'^\d{11}$').hasMatch(code) ? code : ''));

const _source = r'''
(() => {
  const expected = __EXPECTED__;
  if (!expected || window !== top || location.origin !== 'https://sdms.udiseplus.gov.in'
      || window.udiseRosterState) return;
  const original = window.fetch.bind(window);
  // Keep only comparison and school-report fields in the result buffer.
  function select(record, fields) {
    const clean = {};
    for (const name of fields.split(' ')) {
      if (Object.prototype.hasOwnProperty.call(record,name)) clean[name] = record[name];
    }
    return clean;
  }
  const common = 'schoolId studentId yearId schoolUdiseCode udiseCode ';
  const keep = {
    general: common + 'studentName studentCodeNat fatherName motherName dob gender classId classDesc primaryMobile socialCategoryDesc socCatId minorityDesc minorityId uuidStatus nameAsUuid sectionId sectionDesc formStatus statusDesc admnNumber apaarId apaarIdStatus apaarIdStatusDesc guardianName address pincode secondaryMobile email isBplYN aayBplYN ewsYN cwsnYN bloodGroupDesc motherTongueDesc impairmentPercent isRepeater moiDesc',
    enrollment: common + 'admnNumber rollNumber admnStartDate moiId academicStream enrStatusPY classPY enrUnder examResultPy examMarksPy attendancePy languageGroup isRteAvailable rteAmount previousClassExamResult foreignSubGroup optionalSubGroup curricularSubGroup mandatorySubjectGroup languageSubGroup subject1 subject2 subject3 subject4 subject5 subject6 subject7 subject8 subject9 subject10 academicCourse rteQuestion',
    facility: common + 'facilityYn facProvided centralScholarshipYn centralScholarshipId centralScholarship stateScholarshipYn otherScholarshipYn scholarshipAmount facProvidedCwsnYn facProvidedCwsn giftedChildrenYn giftedChildren mentorProvided nurturanceCmpsState nurturanceCmpsNational olympdsNlc digitalCapableYn heightInCm weightInKg distanceFrmSchool parentEducation nccYn nssYn scoutsYn'
  };
  function project(record, type) {
    const result = select(record,keep[type]);
    if (type === 'general') {
      const digits = String(record.uuid || '').replace(/\D/g,'');
      if (digits.length >= 4) result.uuid = digits.slice(-4);
    }
    return result;
  }
  let school = '', roster, state = 'Waiting for school';
  let stopped = false, completed = 0, controller;
  const sections = [
    ['general', 'cy/students/', 'studentName'],
    ['enrollment', 'v2/students/enrolment/', 'admnNumber'],
    ['facility', 'v2/students/facility/', 'facilityYn']
  ];
  function stop(reason) {
    stopped = true;
    state = reason;
    if (controller) controller.abort();
    roster = null;
  }
  const current = () => !stopped && school && schoolRoute() === school;
  window.udiseRosterState = () => JSON.stringify({
    state, completed, total: roster ? roster.length : 0,
    ready: state === 'Ready' && !!current()
  });
  window.cancelUdiseRoster = () => stop('Stopped');
  window.takeUdiseRoster = (offset) => {
    if (!current() || state !== 'Ready') return null;
    return JSON.stringify(roster.slice(offset, offset + 20));
  };
  const base = new URL('/p2/api/', location.origin);
  const schoolRoute = () => {
    const match = location.hash.match(/^#\/school\/([1-9]\d*)\/(?:schoolDashboard\/cy|listAllStudentCy)\/?(?:\?|$)/);
    return match ? match[1] : '';
  };
  async function get(path, label) {
    if (!current()) throw Error('School changed');
    state = label;
    controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 20000);
    try {
      const response = await original(new URL(path, base).href, {
        method:'GET', credentials:'same-origin', mode:'same-origin',
        redirect:'error', cache:'no-store', signal:controller.signal
      });
      if (!response.ok) {
        stop('Portal HTTP ' + response.status + ' · sync stopped');
        throw Error('Portal rejected request');
      }
      const reply = await response.json();
      if (!current() || !reply || reply.status !== true || reply.data == null ||
          reply.hasNext === true || Number(reply.totalPages) > 1) {
        throw Error('Missing or partial response');
      }
      return reply.data;
    } finally {
      clearTimeout(timeout);
    }
  }
  function validYear(row) {
    return row.yearId == null || String(row.yearId) === '13';
  }
  function group(row) {
    return String(row.classId) + '/' + String(row.sectionId);
  }
  async function sync() {
    const profile = await get('cy/school/' + school, 'Checking school and session');
    if (String(profile.schoolId) !== school || String(profile.udiseSchCode) !== expected ||
        String(profile.yearId) !== '13' || profile.sessionStartDate !== '01/04/2026' ||
        profile.sessionEndDate !== '31/03/2027') return stop('Check school and session');

    const stats = await get('v2/section/stats/' + school, 'Checking section totals');
    if (!Array.isArray(stats) || !stats.length) return stop('Missing section totals');
    const counts = new Map();
    const mediums = new Map();
    let total = 0;
    for (const s of stats) {
      if (!s || String(s.schoolId) !== school || !validYear(s) || s.classId == null ||
          s.sectionId == null || counts.has(group(s)) ||
          !Number.isSafeInteger(s.totalEnrolment) || s.totalEnrolment < 0)
        return stop('Invalid section totals');
      counts.set(group(s), s.totalEnrolment);
      if (s.moiDesc && s.moiId != null) mediums.set(String(s.moiId),s.moiDesc);
      total += s.totalEnrolment;
    }
    if (!total) return stop('Empty roster · local data unchanged');
    const list = await get('cy/students/all/' + school, 'Loading all students');
    if (!Array.isArray(list) || list.length !== total) return stop('Incomplete school list');
    const ids = new Set(), pens = new Set();
    for (const row of list) {
      if (!row || !row.studentName || String(row.schoolId) !== school ||
          !validYear(row) || !(counts.get(group(row)) > 0))
        return stop('School, year or section mismatch');
      const key = String(row.studentId), pen = String(row.studentCodeNat || '');
      if (!/^[1-9]\d*$/.test(key) || !Number.isSafeInteger(Number(key)) ||
          ids.has(key) || (pen && pens.has(pen))) return stop('Invalid student ID or PEN');
      ids.add(key);
      if (pen) pens.add(pen);
      counts.set(group(row), counts.get(group(row)) - 1);
    }
    roster = list.map(row => ({list: project(row,'general')}));
    for (const row of roster) {
      for (const [name, path, required] of sections) {
        const d = await get(path + row.list.studentId, 'Reading ' + name);
        if (typeof d !== 'object' || !(required in d) ||
            String(d.studentId) !== String(row.list.studentId) ||
            String(d.schoolId) !== school || !validYear(d) ||
            (name === 'general' && (String(d.yearId) !== '13' || (d.studentCodeNat &&
              String(d.studentCodeNat) !== String(row.list.studentCodeNat)))))
          return stop('Profile or session mismatch');
        row[name] = project(d,name);
        if (name === 'enrollment' && mediums.has(String(d.moiId))) {
          row[name].moiDesc = mediums.get(String(d.moiId));
        }
        await new Promise(resolve => setTimeout(resolve, 400));
      }
      completed++;
    }
    if (current()) state = 'Ready';
  }
  function advance() {
    if (stopped) return;
    if (school) {
      if (!current()) stop('School dashboard closed');
      return;
    }
    school = schoolRoute();
    if (!school) return;
    sync().catch(() => { if (!stopped) stop('Sync interrupted · reload to retry'); });
  }
  window.addEventListener('hashchange', advance);
  window.addEventListener('pagehide', () => stop('Page closed'), {once:true});
  // Angular may update the fragment via replaceState without a hashchange.
  const monitor = setInterval(() => {
    if (stopped) clearInterval(monitor);
    else advance();
  }, 1000);
  if (document.readyState === 'complete') advance();
  else window.addEventListener('load', advance, {once:true});
})();
''';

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
    for (final key in ['sectionId', 'sectionDesc', 'formStatus', 'statusDesc'])
      if ((general[key] ?? list[key]) != null)
        key: (general[key]?.toString().trim().isNotEmpty ?? false) ? general[key] : list[key],
  });
}
