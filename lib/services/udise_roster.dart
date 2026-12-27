import 'dart:convert';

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
  const summary = new Map();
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
    general: common + 'studentName studentCodeNat fatherName motherName dob gender classId classDesc primaryMobile socialCategoryDesc socCatId minorityDesc minorityId uuidStatus nameAsUuid sectionId sectionDesc formStatus statusDesc admnNumber',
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
  let school = '', roster, state = 'Waiting for school', route = '', running = false;
  let stopped = false, completed = 0, controller, lastList, requested = false;
  const sections = [
    ['general', 'cy/students/', 'studentName'],
    ['enrollment', 'v2/students/enrolment/', 'admnNumber'],
    ['facility', 'v2/students/facility/', 'facilityYn']
  ];
  function stop(reason) {
    stopped = true;
    state = reason;
    if (controller) controller.abort();
    roster = lastList = null;
  }
  const current = () => !stopped && route && location.hash.split('?')[0] === route;
  window.udiseRosterState = () => JSON.stringify({
    state, completed, total: roster ? roster.length : 0,
    ready: state === 'Ready' && !!current()
  });
  window.cancelUdiseRoster = () => stop('Stopped');
  window.takeUdiseRoster = (offset) => {
    if (!current() || state !== 'Ready') return null;
    return JSON.stringify(roster.slice(offset, offset + 20));
  };
  function advance() {
    if (!school || stopped || running) return;
    const match = location.hash.match(/^#\/school\/([^/?]+)\/(schoolDashboard\/cy|listAllStudentCy)\/?(?:\?|$)/);
    if (!match) return;
    if (match[1] !== school) return stop('School route mismatch');
    const target = '#/school/' + match[1] + '/listAllStudentCy';
    if (route && route.replace(/\/$/, '') !== target) return stop('School changed');
    const total = summary.get(school);
    if (!total) { state = 'Waiting for section totals'; return; }
    if (match[2] !== 'listAllStudentCy') {
      if (!requested) {
        requested = true;
        state = 'Loading all students';
        location.hash = target;
      }
      return;
    }
    route = location.hash.split('?')[0];
    if (!lastList || lastList.length !== total) {
      state = 'Waiting for full list · ' + total;
      return;
    }
    const ids = new Set(), pens = new Set();
    for (const row of lastList) {
      const key = String(row.studentId), pen = String(row.studentCodeNat || '');
      if (!/^[1-9]\d*$/.test(key) || ids.has(key) || !row.studentName ||
          String(row.schoolId) !== school || (row.yearId != null && +row.yearId !== 13) ||
          (pen && pens.has(pen))) return stop('Invalid school roster');
      ids.add(key);
      if (pen) pens.add(pen);
    }
    roster = lastList.map(row => ({list: project(row,'general')}));
    lastList = null;
    running = true;
    sync().catch(() => { if (!stopped) stop('Sync interrupted · reload to retry'); });
  }
  async function sync() {
    // SDMS serves the APIs from /p2 even when the SPA uses a different base.
    const base = new URL('/p2/api/', location.origin);
    for (const row of roster) {
      for (const [name, path, required] of sections) {
        if (!current()) return stop('List closed');
        state = 'Reading ' + name;
        controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 20000);
        let reply;
        try {
          const response = await original(new URL(path + row.list.studentId, base).href, {
            method:'GET', credentials:'same-origin', mode:'same-origin',
            redirect:'error', cache:'no-store', signal:controller.signal
          });
          if (!response.ok) return stop('Portal HTTP ' + response.status + ' · sync stopped');
          reply = await response.json();
        } finally { clearTimeout(timeout); }
        if (!current()) return;
        const d = reply && reply.data;
        if (!reply || reply.status !== true || !d || typeof d !== 'object' ||
            !(required in d) || String(d.studentId) !== String(row.list.studentId) ||
            String(d.schoolId) !== school || (d.yearId != null && +d.yearId !== 13) ||
            (name === 'general' && (+d.yearId !== 13 || (d.studentCodeNat &&
              String(d.studentCodeNat) !== String(row.list.studentCodeNat)))))
          return stop('Profile or session mismatch');
        row[name] = project(d,name);
        await new Promise(resolve => setTimeout(resolve, 400));
      }
      completed++;
    }
    if (current()) state = 'Ready';
  }
  function inspect(url, reply) {
    if (stopped || !url || new URL(url).origin !== location.origin ||
        !reply || reply.status !== true || !reply.data) return;
    const d = reply.data;
    if (d.activeYearId != null && +d.activeYearId !== 13) return stop('Wrong year');
    if (d.udiseSchCode && d.schoolId && 'sessionStartDate' in d) {
      if (String(d.udiseSchCode) !== expected || +d.yearId !== 13 ||
          d.sessionStartDate !== '01/04/2026' || d.sessionEndDate !== '31/03/2027' ||
          (school && school !== String(d.schoolId))) return stop('Check school and session');
      school = String(d.schoolId);
    } else if (Array.isArray(d) && d.length && d[0] && d[0].schoolId) {
      if (d.every(s => s && s.schoolId === d[0].schoolId && s.sectionId != null &&
          Number.isInteger(s.totalEnrolment) && s.totalEnrolment >= 0)) {
        summary.set(String(d[0].schoolId), d.reduce((n,s) => n + s.totalEnrolment, 0));
      } else if (!running && /\/listAllStudentCy\/?(?:\?|$)/.test(location.hash) &&
          d.every(s => s && s.studentId && s.studentName)) lastList = d;
    }
    advance();
  }
  const send = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send = function(...args) {
    this.addEventListener('load', () => {
      try {
        if (this.status !== 200) return;
        const d = this.responseType === 'json' ? this.response : JSON.parse(this.responseText);
        inspect(this.responseURL, d);
      } catch (_) {}
    }, {once:true});
    return send.apply(this,args);
  };
  window.fetch = function(...args) {
    const result = original(...args);
    result.then(r => {
      if (r.ok && /json/i.test(r.headers.get('content-type') || ''))
        return r.clone().json().then(d => inspect(r.url,d));
    }).catch(()=>{});
    return result;
  };
  window.addEventListener('hashchange', () => {
    if (running && !current()) stop('List closed');
    else advance();
  });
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
  return {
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
      if ((general[key] ?? list[key]) != null) key: general[key] ?? list[key],
  };
}
