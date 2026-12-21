import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/services/udise_profile.dart';

void main() {
  const row = {'studentId': 123, 'studentName': 'Example', 'udiseCode': '101'};
  test('Keeps comparison fields and only the final four Aadhaar digits', () {
    final result = studentProfile({
      ...row, 'uuid': '000000001234', 'other': 'ignore', 'dob': null,
    }, '101');
    expect(result, {'studentId': 123, 'studentName': 'Example', 'uuid': '1234'});
  });

  test('Rejects wrong school and missing identity', () {
    expect(() => studentProfile(row, '102'), throwsFormatException);
    expect(() => studentProfile({...row, 'studentId': ''}, '101'), throwsFormatException);
    expect(() => studentProfile({...row, 'studentName': null}, '101'), throwsFormatException);
  });
}
