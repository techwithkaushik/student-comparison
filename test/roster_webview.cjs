// Offline WebView checks. No portal requests or student fixtures.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const source = fs.readFileSync('lib/services/udise_roster.dart', 'utf8')
  .split("r'''")[1].split("'''")[0].replace('__EXPECTED__','"00000000001"');
async function scenario(mode) {
  const location = new URL('https://sdms.udiseplus.gov.in/example/#/school/1/schoolDashboard/cy');
  if (mode === 'otherSchool') location.hash = '#/school/2/schoolDashboard/cy';
  const requests = [];
  class X extends EventTarget {
    send(data) {
      this.responseURL = location.href;
      this.responseType = 'json';
      this.response = {status:true,data};
      this.status = 200;
      this.dispatchEvent(new Event('load'));
    }
  }
  const page = new EventTarget();
  page.fetch = async (url, options) => {
    assert.equal(options.method, 'GET');
    assert.equal(options.redirect, 'error');
    requests.push(url);
    const studentId = Number(url.split('/').pop());
    const row = {schoolId:1, studentId, yearId:13, studentName:'Test',
      admnNumber:'001', facilityYn:1};
    if (mode === 'wrong') row.studentId++;
    return {ok:mode!=='expired',status:403,json:async()=>({status:true,data:row})};
  };
  new Function('window','top','location','XMLHttpRequest','setTimeout',source)(
    page,page,location,X,(fn,t)=>{if (t===400) fn();});
  const emit = data=>new X().send(data);
  emit([{schoolId:1,sectionId:1,totalEnrolment:2}]);
  emit({schoolId:1,yearId:mode==='old'?12:13,udiseSchCode:'00000000001',
    sessionStartDate:'01/04/2026',sessionEndDate:'31/03/2027'});
  const row = {schoolId:1, studentId:2,studentName:'Test',acYearId:9};
  emit([row]);
  assert.equal(requests.length,0);
  emit([row,{...row,studentId:3}]);
  await new Promise(resolve=>setImmediate(resolve));
  const result=JSON.parse(page.udiseRosterState());
  assert.equal(result.ready, mode==='ok');
  assert.equal(requests.length,mode==='ok'?6:['old','otherSchool'].includes(mode)?0:1);
  if (result.ready) {
    assert.equal(JSON.parse(page.takeUdiseRoster(0)).length,2);
    assert.deepEqual(requests,[2,3].flatMap(id=>[
      'cy/students/', 'v2/students/enrolment/', 'v2/students/facility/'
    ].map(path=>'https://sdms.udiseplus.gov.in/p2/api/'+path+id)));
  }
}
(async()=>{for(const mode of ['ok','wrong','expired','old','otherSchool']) await scenario(mode);})();
