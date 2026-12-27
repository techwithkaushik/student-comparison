import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/matching/display_fields.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/shared_fields.dart';
import 'package:student_comparison/matching/udise_sync_normalization.dart';

void main() {
  test('Ignore explicit NA and normalize coded labels', () {
    UdiseStudent student(String desc) => UdiseStudent.fromJson(normalizeSyncedUdise({
      'minorityDesc':desc, 'minorityId':7,
    }));
    expect(student('7 - NA').religionNormValue, isEmpty);
    expect(student('1 - MUSLIM').religionNormValue, 'MUSLIM');
  });

  test('Display scalar fields once and mask Aadhaar on both reports', () {
    final fields = visibleFields({
      'studentId':1, 'uuid':'1234',
      'enrollment':{'studentId':1, 'admnNumber':'0021'},
      'facility':{'studentId':1, 'heightInCm':120},
    });
    expect(fields, {'uuid':'**** **** 1234','admnNumber':'0021','heightInCm':'120'});
    expect(displayValue('Aadhar Number','123456781234'),'**** **** 1234');
    expect(displayValue('uuid','9999'),isEmpty);
    expect(displayLabel('admnNumber'),'SR No.');
  });

  test('Compare admission date independently from SR and prefer enrollment', () {
    final p = PspStudent.fromJson({'SR No':'21.0','Date of Admission':'1.4.2026'});
    List<String> differences(String? sr, String? date) {
      final u = UdiseStudent.fromJson({
        if (sr != null) 'admnNumber':'old',
        'enrollment':{'admnNumber':sr,'admnStartDate':date},
      });
      return sharedFields(p,u).where((e)=>e.mismatch).map((e)=>e.reason).toList();
    }
    expect(differences('21','2026-04-01T00:00:00'),isEmpty);
    expect(differences(null,'2026-04-02'),['FIELD_ADMISSIONDATE_MISMATCH']);
    expect(differences('22',null),['FIELD_SRNO_MISMATCH']);
  });
}
