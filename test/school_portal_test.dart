import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/screens/school_portal.dart';

void main() {
  test('Official login routes and portal boundaries', () {
    expect(SchoolPortal.psp.login.toString(),
        'https://rajpsp.rajasthan.gov.in/home/schoollogin.aspx');
    expect(SchoolPortal.udise.login.toString(),
        'https://auth.udiseplus.gov.in/login');
    for (final portal in SchoolPortal.values) {
      expect(portal.allows(portal.login), isTrue);
      expect(portal.allows(portal.login.replace(scheme: 'http')), isFalse);
      expect(portal.allows(Uri.parse('https://${portal.domain}.example.org')), isFalse);
      expect(portal.allows(null), isFalse);
    }
    expect(SchoolPortal.udise.allows(Uri.parse('https://sdms.udiseplus.gov.in/')), isTrue);
    expect(SchoolPortal.psp.allows(SchoolPortal.udise.login), isFalse);
  });

  testWidgets('Both logins fit on narrow school cards', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 210, child: PortalButtons(school: 'School')),
      ),
    ));
    expect(find.text('PSP Login'), findsOneWidget);
    expect(find.text('UDISE+ Login'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
