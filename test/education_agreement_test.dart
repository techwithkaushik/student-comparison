import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/display_fields.dart';
import 'package:student_comparison/matching/matching_engine.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/review.dart';
import 'package:student_comparison/matching/shared_fields.dart';

ComparisonRow pair(String answer, int? code, {String? number = '012'}) {
  final p = PspStudent.fromJson({
    'Student Name':'Example', 'DOB':'04/05/2016', 'Religion':'Hindu',
    'SR No.':'012', 'Date of Admission':'01/04/2026',
    'Getting Free Education':answer,
  });
  final u = UdiseStudent.fromJson({
    'studentName':'EXAMPLE', 'dob':'2016-05-04', 'minorityDesc':'7 - NA',
    'enrollment':{'admnNumber':number,'admnStartDate':'2026-04-01','isRteAvailable':code},
  });
  return reviewedRow(ComparisonRow(
    psp:p, udise:u, type:MatchType.matched, score:95,
    matchTier:3, diffs:compareStudents(p,u),
  ),{});
}

void main() {
  test('Keep PSP Not Applicable visible and group it with non-participation', () {
    for (final answer in ['Not Applicable','Not Aplicable','N/A','No']) {
      final row = pair(answer,2);
      expect(hasReportMismatch(row),isFalse);
      expect(headerChecks(row)[1].rteBadge,'NON-RTE');
      expect(fieldAgreement(row).summary,'100% · 5/5 fields');
      expect(row.score,95);
    }
    expect(displayValue('Getting Free Education','Not Applicable'),'Not Applicable');
    expect(headerChecks(pair('Not Applicable',1))[1].psp,'Not Applicable');
    expect(headerChecks(pair('Yes',1))[1].rteBadge,'RTE');
    expect(fieldAgreement(pair('Yes',1)).percent,'100%');
  });

  test('Missing values, unknown code and contradictory answers stay visible', () {
    for (final row in [pair('Yes',2),pair('No',1),pair('Not Applicable',1),pair('Yes',9)]) {
      expect(row.issues,{'FIELD_GETTINGFREEEDUCATION_MISMATCH'});
      expect(fieldAgreement(row).percent,'80%');
    }
    for (final row in [pair('Not Applicable',null),pair('',2)]) {
      expect(row.issues,{'FIELD_GETTINGFREEEDUCATION_MISSING'});
    }
    final row = pair('Yes',null,number:null);
    expect(fieldAgreement(row).summary,'60% · 3/5 fields');
    final ignored = reviewedRow(row,row.issues);
    expect(fieldAgreement(ignored).summary,'100% · 3/3 fields');
    expect(fieldAgreement(reviewedRow(ignored,{})).percent,'60%');
  });
}
