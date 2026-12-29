import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/review.dart';
import 'package:student_comparison/matching/rte_fee.dart';
import 'package:student_comparison/matching/shared_fields.dart';
import 'package:student_comparison/presentation/comparison/widgets/profile_badges.dart';

void main() {
  test('Fees compare exact paise, including zero, without guessing missing fees', () {
    expect(feePaise('₹6,500.50'),650050);
    expect(feePaise('0'),0);
    for (final input in ['', '0.001','-50','1,2','NaN']) {
      expect(feePaise(input),isNull);
    }
    expect(feeText(650050),'6500.50');
  });

  Map<String,dynamic> student(Object? amount,{int rte = 1}) => {
    'studentId':4, 'classId':3,
    'enrollment':{'isRteAvailable':rte,'rteAmount':amount},
  };
  const fees = {'3':650000,'4':800000};
  test('Only compare configured UDISE RTE classes', () {
    expect(RteFee.fromStudent(student(6500,rte:2),fees),isNull);
    expect(RteFee.fromStudent(student(6500),fees)!.problem,isFalse);
    expect(RteFee.fromStudent(student('6500.01'),fees)!.problem,isTrue);
    expect(RteFee.fromStudent(student(null),fees)!.reason,RteFee.missing);
    expect(RteFee.fromStudent(student(5000),{})!.problem,isFalse);
    expect(RteFee.fromStudent({...student(50),'classId':9},fees),isNull);
  });

  test('Review school fees without changing the original source pairing', () {
    final row = ComparisonRow(psp:null,udise:UdiseStudent.fromJson(student(6300)),
        type:MatchType.notInPsp,diffs:const ['UDISE_BUT_NOT_IN_PSP'],score:0,matchTier:0);
    final result = reviewedRow(row,{},fees:fees);
    expect(result.type,MatchType.notInPsp);
    expect(hasReportMismatch(result),isTrue);
    expect(result.issues,{RteFee.mismatch});
    expect(hasReportMismatch(reviewedRow(result,{RteFee.mismatch})),isFalse);
    expect(hasReportMismatch(reviewedRow(result,{},fees:{'3':630000})),isFalse);
  });

  test('Fee contributes once to paired report and Ignore removes the check', () {
    final row = ComparisonRow(
      psp: PspStudent.fromJson({
        'Student Name':'Example','Studying in Class':'Third','SR No.':'001',
        'Getting Free Education':'Yes','Date of Admission':'01/04/2026',
      }),
      udise: UdiseStudent.fromJson({
        ...student(6400),'studentName':'Example','admnNumber':'001',
        'admnStartDate':'01/04/2026',
      }),
      type:MatchType.matched,diffs:const [],score:95,matchTier:2,
    );
    final result = reviewedRow(row,{},fees:fees);
    expect(result.issues,{RteFee.mismatch});
    expect(fieldAgreement(result).total,6);
    expect(fieldAgreement(result).matched,5);
    final ignored = reviewedRow(result,result.issues);
    expect(fieldAgreement(ignored).total,5);
    expect(fieldAgreement(ignored).percent,'100%');
    expect(ignored.score,95);
  });

  test('Separate status overrides inferred status and unknown stays unknown', () {
    expect(ProfilePart.gp.complete({'formStatus':1}),isTrue);
    expect(ProfilePart.ep.complete({'formStatus':1}),isFalse);
    expect(ProfilePart.fp.complete({'formStatus':6,'fpStatus':'Pending'}),isFalse);
    expect(ProfilePart.fp.complete({'formStatus':99,'statusDesc':'ACTIVE'}),isNull);
  });
}
