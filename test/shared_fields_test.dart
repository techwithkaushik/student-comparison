import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/bloc/comparison_bloc.dart';
import 'package:student_comparison/matching/matching_engine.dart';
import 'package:student_comparison/matching/models.dart';
import 'package:student_comparison/matching/shared_fields.dart';

void main() {
  final p = PspStudent.fromJson({
    'Student NIC ID':'P001', 'Student Name':'Test Student',
    'Father Name':'Test Parent', 'DOB':'02/03/2016', 'Studying in Class':'First',
    'Gender':'Female', 'SR No.':'0009', 'Admission Date':'1.4.2026',
    'Section':'a', 'Getting Free Education':'Yes', 'Roll No.':'03',
    'PEN No.':'1234', 'Medium':'Hindi', 'Height (cm)':'120.0',
    'Scholarship Amount':0, 'Digital Capable Yn':'No',
    'APAAR ID':'', 'PSP Only':'local', 'Mobile Number':'9999999999',
    'Aadhar Number':'1234',
  });
  final core = <String,dynamic>{
    'studentName':'TEST STUDENT', 'studentId':9, 'studentCodeNat':'1234',
    'fatherName':'Test Parent','dob':'2016-03-02','classId':1,'gender':2,
    'primaryMobile':'9999999999','uuid':'1234',
  };
  UdiseStudent student(String sr) => UdiseStudent.fromJson({
    ...core, 'sectionDesc':'A','apaarId':'0001',
    'enrollment':{'admnNumber':sr,'admnStartDate':'2026-04-01',
      'isRteAvailable':1,'rollNumber':'03','moiDesc':'HINDI'},
    'facility':{'heightInCm':120,'scholarshipAmount':0,'digitalCapableYn':2},
  });
  test('Normalize shared columns including nested enrollment and facility', () {
    final fields = sharedFields(p,student('0009')).toList();
    expect(fields,hasLength(10));
    expect(fields.any((f)=>f.mismatch),isFalse);
    expect(fields.map((f)=>f.udiseKey),containsAll([
      'admnNumber','admnStartDate','sectionDesc','isRteAvailable','rollNumber',
      'studentCodeNat','moiDesc','heightInCm','scholarshipAmount','digitalCapableYn',
    ]));
    expect(sharedFields(p,student('')).any((f)=>f.udiseKey=='admnNumber'),isFalse);
  });
  test('Additional differences never change the existing pairing, tier or score', () {
    final baseline = runMatchingEngine([p],[UdiseStudent.fromJson(core)]).single;
    final row = runMatchingEngine([p],[student('9')]).single;
    expect(row.type,baseline.type);
    expect(row.matchTier,baseline.matchTier);
    expect(row.score,baseline.score);
    expect(row.diffs,contains('FIELD_SRNO_MISMATCH'));
    expect(hasCoreIdentityMismatch(row.diffs),isFalse);
    final state = ComparisonState.derive(rows:[row],filter:'ALL',classFilter:'1',
      search:'',searchActive:false,remarks:const {},statusFilters:const {'MISMATCH'},
      diffFilters:const {'FIELD_SRNO_MISMATCH'});
    expect(state.filteredRows,[row]);
    expect(state.countDiff('FIELD_SRNO_MISMATCH'),1);
  });
}
