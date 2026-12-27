import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/services/portal_reports.dart';

void main() {
  const student = {'studentId': 12, 'studentName': 'Example', 'udiseCode': '101'};
  test('Reads UDISE student JSON envelopes', () {
    for (final payload in [
      [student],
      {'data': [student]},
      {'result': {'data': [student]}},
    ]) {
      expect(udiseStudents(utf8.encode(jsonEncode(payload)), '101'), [student]);
    }
  });
  test('Rejects incomplete, duplicate and cross-school reports', () {
    for (final payload in [
      [],
      [student, student],
      [student, null],
      [{'studentName': 'Example'}],
      {'totalPages': 2, 'data': [student]},
      {'schoolUdiseCode': '102', 'data': [student]},
      [{...student, 'udiseCode': '102'}],
    ]) {
      expect(() => udiseStudents(utf8.encode(jsonEncode(payload)), '101'),
          throwsFormatException);
    }
  });

  test('Import a complete local session export and reject a partial one', () {
    const common = {'schoolId': 8, 'studentId': 3};
    const identity = {...common, 'studentName': 'Test', 'classId': 1, 'sectionId': 1};
    final report = <String,dynamic>{
      'format':'udise-school-v1','session':'2026-27','count':1,
      'schoolProfile':{'schoolId':8,'schoolName':'Example School','udiseSchCode':'00000000008','yearId':13,
        'sessionStartDate':'01/04/2026','sessionEndDate':'31/03/2027'},
      'sections':[{'schoolId':8,'classId':1,'sectionId':1,'totalEnrolment':1}],
      'data':[{
        'list':identity,
        'general':{...identity,'yearId':13},
        'enrollment':{...common,'admnNumber':'0012'},
        'facility':{...common,'facilityYn':1},
      }],
    };
    final bytes = utf8.encode(jsonEncode(report));
    final school = <String,dynamic>{};
    expect(udiseStudents(bytes,'00000000008',schoolDetails:school).single['admnNumber'],'0012');
    expect(school['schoolName'],'Example School');
    expect(school['session'],'2026-27');
    expect(() => udiseStudents(bytes,'00000000009'),throwsFormatException);
    report['count'] = 2;
    expect(() => udiseStudents(utf8.encode(jsonEncode(report)),'00000000008'),
        throwsFormatException);
  });
}
