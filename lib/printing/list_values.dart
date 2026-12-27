import '../matching/normalizers.dart';
import '../matching/shared_fields.dart';

/// Format only the already-masked display value. Custom headers do not
/// change which field is being printed.
String listPrintValue(String key, String value) {
  if (canonicalField(key) == 'isRteAvailable') {
    return educationAnswer(value) == 'YES' ? 'Yes' : 'No';
  }
  switch (fieldKey(key)) {
    case 'gender':
      return const {'MALE': 'M', 'FEMALE': 'F'}[genderNorm(value)] ?? value;
    case 'category':
    case 'socialcategory':
    case 'socialcategorydesc':
    case 'soccatid':
      final category = socialCatNorm(value);
      return const {
        'GENERAL': 'GEN',
        'SCHEDULED CASTE': 'SC',
        'SCHEDULED TRIBE': 'ST',
        'OTHER BACKWARD CLASS': 'OBC',
        'OTHER BACKWARD CLASSES': 'OBC',
        'SPECIAL BACKWARD CLASS': 'SBC',
      }[category] ?? category;
    default:
      return value;
  }
}
