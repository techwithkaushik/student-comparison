import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/printing/list_values.dart';

void main() {
  test('Compact PSP and UDISE list values', () {
    expect(listPrintValue('Gender', 'Male'), 'M');
    expect(listPrintValue('gender', '2'), 'F');
    expect(listPrintValue('Gender', ''), '');
    expect(listPrintValue('Social Category', 'GENERAL'), 'GEN');
    expect(listPrintValue('socCatId', '4'), 'OBC');
    expect(listPrintValue('socialCategoryDesc', '2 - SC'), 'SC');
    expect(listPrintValue('Category', 'SBC'), 'SBC');
    expect(listPrintValue('uuid', '**** **** 1234'), '**** **** 1234');
    expect(listPrintValue('SR No.', '0012'), '0012');
  });

  test('Only affirmative RTE answers print Yes', () {
    for (final key in ['Getting Free Education', 'RTE', 'isRteAvailable']) {
      for (final value in ['Yes', 'YES', '1']) {
        expect(listPrintValue(key, value), 'Yes');
      }
      for (final value in ['No', 'Not Applicable', '', 'Code 9', '2']) {
        expect(listPrintValue(key, value), 'No');
      }
    }
  });
}
