import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/udise_details.dart';
import 'package:student_comparison/presentation/comparison/widgets/profile_badges.dart';

void main() {
  test('Profile display keeps the masked ID and uses the portal section order', () {
    final source = <String,dynamic>{
      'formStatus': 6, 'uuid': '1234', 'studentName': 'Example',
      'motherTongueDesc': '30 - HINDI - BRAJBHASHA',
      'enrollment': <String,dynamic>{
        'moiId': 19, 'examResultPy': 1, 'previousClassExamResult': {'1':'Passed'},
        'mandatorySubjectGroup': [401,402,404], 'subject1': 0,
        'isRteAvailable': 2, 'rteAmount': 0,
      },
      'facility': <String,dynamic>{'facilityYn':9, 'nccYn':2, 'parentEducation':1},
    };
    final fields = udiseDetails(source);
    final groups = udiseGroups(fields,source);
    expect(groups.keys, ['General','Enrollment','Facility']);
    expect(groups['General']!.first,'studentName');
    expect(fields['uuid'],'**** **** 1234');
    expect(fields['motherTongueDesc'],source['motherTongueDesc']);
    expect(groups['Enrollment'],contains('moiDesc'));
    expect(fields['examResultPy'],'Passed');
    expect(fields['mandatorySubjectGroup'],'Mathematics, Science, Social Science');
    expect(fields['rteAmount'],'NA');
    expect(fields.containsKey('subject1'),isFalse);
    expect(groups['Facility'],['facilityYn','nccYn','parentEducation']);
    expect(fields['facilityYn'],'NA');
    expect(fields['nccYn'],'NO');
    expect(fields['parentEducation'],'Primary');
  });

  test('RTE zero fee and unfamiliar subject codes survive', () {
    final fields = udiseDetails({
      'isRteAvailable':1, 'rteAmount':0, 'mandatorySubjectGroup':[401,905],
    });
    expect(fields['rteAmount'],'0');
    expect(fields['mandatorySubjectGroup'],'Code 401, 905');
  });

  testWidgets('Each badge opens its own profile', (tester) async {
    ProfilePart? opened;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProfileBadges(
      student: const {'gpStatus':'Complete','epStatus':'Pending'},
      onOpen: (part) => opened = part,
    ))));
    for (final part in ProfilePart.values) {
      await tester.tap(find.text(part.code));
      await tester.pumpAndSettle();
      expect(opened, part);
    }
  });
}
