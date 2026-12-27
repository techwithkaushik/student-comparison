import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/normalizers.dart';
import 'package:student_comparison/matching/shared_fields.dart';
import 'package:student_comparison/matching/review.dart';
import 'package:student_comparison/matching/matching_engine.dart';
import 'package:student_comparison/presentation/comparison/widgets/comparison_student_row.dart';

void main() {
  final p = PspStudent.fromJson({
    'Student NIC ID':'N1','Student Name':'Example','Religion':'Hindu',
    'Getting Free Education':'Yes','SR No.':'22','Admission Date':'01/04/2026',
    'Mother Tongue':'Hindi','Height (cm)':110,
  });
  final u = UdiseStudent.fromJson({
    'studentId':1,'studentName':'Example','minorityId':7,'minorityDesc':'NA',
    'motherTongueDesc':'30 - HINDI - Brajbhasha',
    'enrollment':{'admnNumber':'21','isRteAvailable':2},
    'facility':{'heightInCm':110},
  });
  final row = reviewedRow(ComparisonRow(psp:p,udise:u,type:MatchType.matched,
      score:90,matchTier:2,diffs:compareStudents(p,u)),{});
  test('Language family, conditional religion and class aliases',(){
    expect(languagePresent('Hindi','69 - HINDI - Rajasthani'),isTrue);
    expect(languagePresent('Hindi','English'),isFalse);
    expect(languagePresent('Hindi','Hindish'),isFalse);
    expect(udiseReligion(row),'HINDU');
    expect(u.religionNormValue,isEmpty);
    expect(['Eight','8th','Eighth','VIII','Class 8'].map(classNum).toSet(),{8});
  });
  test('Ignore and undo while keeping the original pairing and scores',(){
    expect(row.issues,{'FIELD_SRNO_MISMATCH','FIELD_GETTINGFREEEDUCATION_MISMATCH','FIELD_ADMISSIONDATE_MISSING'});
    final hidden=reviewedRow(row,row.issues);
    expect(hasReportMismatch(hidden),isFalse);
    expect(hidden.score,row.score);
    expect(hidden.udise,same(u));
    expect(reviewedRow(hidden,{}).issues,row.issues);
  });
  testWidgets('Generated APAAR stays to the right of the RTE badge', (tester) async {
    final student = UdiseStudent.fromJson({...u.raw, 'apaarId':'123456789012', 'apaarIdStatus':1});
    final record = ComparisonRow(psp:p, udise:student, type:row.type,
        score:row.score, matchTier:row.matchTier, diffs:row.diffs);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[
      ComparisonStudentRow(row:record,hasRemark:false,statusText:'MATCHED',
        statusColor:Colors.green,remark:'',onRemarkTap:(){},saveReview:(_) async {}),
    ]))));
    final badge = tester.getCenter(find.text('APAAR'));
    final rte = tester.getCenter(find.text('RTE'));
    expect(badge.dx,greaterThan(rte.dx));
    expect(badge.dy,closeTo(rte.dy,1));
  });

  testWidgets('Compact header, switch and categorized reports',(tester) async {
    tester.view.physicalSize=const Size(340,720);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Set<String>? saved;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[
      ComparisonStudentRow(row:row,hasRemark:false,statusText:'MATCHED',
        statusColor:Colors.green,remark:'',onRemarkTap:(){},
        saveReview:(hidden) async { saved=hidden; }),
    ]))));
    expect(find.text('APAAR'),findsNothing);
    expect(find.text('SR No.'),findsNothing);
    expect(find.text('Getting Free Education'),findsNothing);
    await tester.tap(find.text('Mismatch ▾'));
    await tester.pumpAndSettle();
    expect(find.byType(Switch),findsNWidgets(3));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(saved,hasLength(1));
    for (final side in ['PSP','UDISE']) {
      await tester.tap(find.text(side));
      await tester.pumpAndSettle();
      for (final name in ['General','Enrollment','Facility']) {
        expect(find.textContaining('$name  ·'),findsOneWidget);
      }
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(),isNull);
  });
}
