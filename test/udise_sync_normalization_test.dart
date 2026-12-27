import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/udise_sync_normalization.dart';
import 'package:student_comparison/services/udise_roster.dart';
import 'package:student_comparison/student_features.dart';

void main() {
  test('Synced UDISE comparison fields follow the PSP matching rules', () {
    const identity = {'schoolId': 8, 'studentId': 21};
    final row = rosterStudent({
      'list': <String, dynamic>{
        ...identity, 'studentName': ' Ada   Test ', 'studentCodeNat': ' 00021 ',
        'fatherName': ' parent  one ', 'motherName': ' Parent Two ',
        'classId': 'VIII', 'classDesc': ' viii ', 'gender': 2,
        'dob': '2015-03-02T00:00:00', 'primaryMobile': '000-000 0001',
        'socCatId': 4, 'minorityId': 7, 'apaarId': ' 00012 ',
        'apaarIdStatusDesc': ' Generated ', 'sectionDesc': ' a ',
      },
      'general': <String, dynamic>{
        ...identity, 'yearId': 13, 'studentName': 'Ada Test',
        'studentCodeNat': '00021', 'fatherName': ' ', 'sectionDesc': '',
        'apaarId': null, 'uuid': '000000001234', 'nameAsUuid': ' Ada Test ',
      },
      'enrollment': <String, dynamic>{
        ...identity, 'admnNumber': ' 0007 ', 'admnStartDate': '1.4.2026',
        'rollNumber': ' 002 ', 'attendancePy': 0,
      },
      'facility': <String, dynamic>{
        ...identity, 'facilityYn': 0, 'facProvided': ['  Books  '],
      },
    }, '00000000008');
    final u = UdiseStudent.fromJson(row);
    expect(u.studentName, 'ADA TEST');
    expect(u.fatherName, 'PARENT ONE');
    expect(u.motherName, 'PARENT TWO');
    expect(u.nameAsUuid, 'ADA TEST');
    expect(u.uuidLast4, '1234');
    expect(u.dob, '02/03/2015');
    expect(u.classId, '8');
    expect(u.classDescCanon, '8');
    expect(u.gender, 'FEMALE');
    expect(u.mobile, '0000000001');
    expect(u.socialCategory, 'OBC');
    expect(u.religion, 'HINDU');
    expect(u.studentCodeNat, '00021');
    expect(row['sectionDesc'], 'A');
    expect(row['apaarId'], '00012');
    expect(row['apaarIdStatusDesc'], 'GENERATED');
    expect(row['admnNumber'], '0007');
    expect(row['enrollment']['admnStartDate'], '01/04/2026');
    expect(row['rollNumber'], '002');
    expect(row['attendancePy'], 0);
    expect(row['facility']['facProvided'], ['Books']);
    expect(normalizeSyncedUdise(row), row);
  });

  test('Blank responses preserve existing SR number and nested details', () {
    final row = mergeSyncedUdise({
      'admnNumber': '0009',
      'enrollment': <String, dynamic>{'admnNumber': '0009', 'attendancePy': 12},
    }, {
      'admnNumber': ' ',
      'enrollment': <String, dynamic>{'admnNumber': null, 'attendancePy': 0},
    });
    expect(row['admnNumber'], '0009');
    expect(row['enrollment']['admnNumber'], '0009');
    expect(row['enrollment']['attendancePy'], 0);
  });

  test('Student editing stays disabled', () {
    expect(studentEditingEnabled, isFalse);
  });
}
