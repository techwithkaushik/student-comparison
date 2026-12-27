import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/services/udise_roster.dart';

void main() {
  const code = '00000000001';
  const identity = {'schoolId': 1, 'studentId': 2};
  const student = {...identity, 'studentName': 'Example', 'studentCodeNat': '003'};
  final record = <String, dynamic>{
    'list': <String, dynamic>{...student, 'acYearId': 9, 'yearId': null},
    'general': <String, dynamic>{...student, 'yearId': 13},
    'enrollment': <String, dynamic>{...identity, 'admnNumber': '0007'},
    'facility': <String, dynamic>{...identity, 'facilityYn': 1},
  };
  test('Use the current year and retain leading zeros', () {
    final row = rosterStudent(record, code);
    expect(row['admnNumber'], '0007');
    expect(row['yearId'], 13);
    expect(row['schoolUdiseCode'], code);
  });
  test('Reject cross-student, cross-school and cross-year records', () {
    for (final change in [{'studentId': 3}, {'schoolId': 9}, {'yearId': 12}]) {
      expect(() => rosterStudent({
        ...record, 'facility': <String, dynamic>{...identity, 'facilityYn': 1, ...change},
      }, code), throwsFormatException);
    }
  });
}
