// Offline WebView checks. No live requests or real students.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const source = fs.readFileSync('lib/services/udise_roster.dart', 'utf8')
  .split("r'''")[1].split("'''")[0].replace('__EXPECTED__','"00000000001"');
async function scenario(mode, n=2) {
  const location = new URL('https://sdms.udiseplus.gov.in/example/#/login');
  const requests = [], page = new EventTarget();
  const base = 'https://sdms.udiseplus.gov.in/p2/api/';
  const school = {schoolId:1,yearId:mode==='old'?12:13,
    udiseSchCode:mode==='otherSchool'?'00000000002':'00000000001',
    sessionStartDate:'01/04/2026',sessionEndDate:'31/03/2027'};
  const stats = [{schoolId:1,classId:1,sectionId:1,totalEnrolment:n}];
  const list = Array.from({length:n},(_,i)=>({schoolId:1,studentId:i+2,
    studentName:'Test',apaarId:'0001',apaarIdStatusDesc:'Generated',classId:1,sectionId:1,acYearId:9,yearId:null}));
  if(mode==='partial') list.pop();
  if(mode==='duplicate') list[1].studentId=2;
  if(mode==='section') list[1].sectionId=2;
  if(mode==='mixed') list[1].schoolId=2;
  const initial = ['cy/school/1','v2/section/stats/1','cy/students/all/1'];
  page.fetch = async (url,options) => {
    assert.equal(options.method,'GET');
    assert.equal(options.redirect,'error');
    assert.equal(options.credentials,'same-origin');
    assert(url.startsWith(base));
    const path=url.slice(base.length);
    requests.push(path);
    const index=initial.indexOf(path);
    const data=index>=0?[school,stats,list][index]:{
      schoolId:1, studentId:Number(path.split('/').pop())+(mode==='wrong'?1:0),
      yearId:13, studentName:'Test', admnNumber:'001', facilityYn:1
    };
    if(mode==='cancel' && requests.length===3) page.cancelUdiseRoster();
    return {ok:mode!=='expired',status:403,json:async()=>({status:true,data})};
  };
  new Function('window','top','location','document','setTimeout','setInterval',source)(
    page,page,location,{readyState:'complete'},(fn,t)=>{if(t===400)fn();},()=>0);
  assert.equal(requests.length,0);
  location.hash='#/school/1/schoolDashboard/cy';
  page.dispatchEvent(new Event('hashchange'));
  page.dispatchEvent(new Event('hashchange'));
  await new Promise(resolve=>setImmediate(resolve));
  const state=JSON.parse(page.udiseRosterState());
  assert.equal(state.ready,mode==='ok',mode);
  if(mode==='ok'){
    assert.equal(state.completed,n);
    assert.deepEqual(requests,[...initial,...list.flatMap(row=>[
      'cy/students/', 'v2/students/enrolment/', 'v2/students/facility/'
    ].map(path=>path+row.studentId))]);
    const rows=[];
    for(let offset=0;offset<n;offset+=20) rows.push(...JSON.parse(page.takeUdiseRoster(offset)));
    assert.equal(rows.length,n);
    assert.equal(rows[0].list.apaarId,'0001');
    assert.equal(rows[0].list.apaarIdStatusDesc,'Generated');
    assert.equal(rows[n-1].enrollment.admnNumber,'001');
    assert.equal(location.hash,'#/school/1/schoolDashboard/cy');
    console.log(n,'students,', requests.length,'mock requests');
  } else {
    assert.equal(page.takeUdiseRoster(0),null);
    assert.equal(requests.length, ['old','otherSchool','expired'].includes(mode)?1:mode==='wrong'?4:3,mode);
  }
}
(async()=>{
  for(const mode of ['ok','wrong','expired','old','otherSchool','mixed','section','duplicate','partial','cancel'])
    await scenario(mode);
  await scenario('ok',239);
})();
