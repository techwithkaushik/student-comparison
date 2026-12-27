// Keep one profile in the current UDISE+ document only. Never read request
// headers or bodies. Flutter pulls the snapshot on an explicit user action.
const udiseProfileScript = r'''
(() => {
  const official = value => {
    const u = new URL(value);
    return u.protocol === 'https:' && !u.port &&
      /(^|\.)udiseplus\.gov\.in$/.test(u.hostname);
  };
  if (window !== top || !official(location.href) || window.readUdiseStudent) return;
  let current, route, generation = 0;
  document.addEventListener('click', e => {
    const button = e.target.closest?.('button,a,[role="button"]');
    if (button && /edit/i.test([button.innerText, button.title,
        button.getAttribute('aria-label')].join(' '))) {
      generation++;
      current = null;
    }
  }, true);
  function inspect(url, value, started) {
    try {
      if (!url || !official(url) || generation !== started) return;
      let code;
      for (let depth = 0; depth < 7 && value; depth++) {
        if (Array.isArray(value)) {
          if (value.length !== 1) return;
          value = value[0];
          continue;
        }
        if (typeof value !== 'object') return;
        for (const key of ['schoolUdiseCode','udiseCode']) {
          const next = String(value[key] ?? '').trim();
          if (next && code && next !== code) return;
          if (next) code = next;
        }
        if (value.studentId && value.studentName &&
            ('dob' in value || 'fatherName' in value || 'studentCodeNat' in value)) {
          current = JSON.stringify({...value, schoolUdiseCode: code});
          route = location.href;
          return;
        }
        value = value.data ?? value.result ?? value.studentProfile ??
                value.studentDetails ?? value.student ?? value.content;
      }
    } catch (_) {}
  }
  window.readUdiseStudent = () => route === location.href ? current : null;
  const send = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send = function(...args) {
    const started = generation;
    this.addEventListener('load', () => {
      try {
        if (this.status !== 200 || !official(this.responseURL)) return;
        if (this.responseType === 'json') inspect(this.responseURL, this.response, started);
        else if (!this.responseType || this.responseType === 'text') {
          const text = this.responseText;
          if (text.length < 1048576 && text.includes('"studentId"'))
            inspect(this.responseURL, JSON.parse(text), started);
        }
      } catch (_) {}
    }, {once:true});
    return send.apply(this, args);
  };
  const original = window.fetch;
  if (original) window.fetch = function(...args) {
    const started = generation;
    const pending = original.apply(this, args);
    pending.then(r => {
      if (r.ok && official(r.url) && /json/i.test(r.headers.get('content-type') || ''))
        return r.clone().json().then(data => inspect(r.url, data, started));
    }).catch(() => {});
    return pending;
  };
})();
''';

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
