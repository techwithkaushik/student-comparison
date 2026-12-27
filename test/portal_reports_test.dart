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
}
