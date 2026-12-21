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

  test('Only UDISE child windows may start blank before SSO', () {
    final blank = Uri.parse('about:blank');
    const portal = SchoolPortal.udise;
    expect(portal.allowsNavigation(blank, child: true), isTrue);
    expect(portal.allowsNavigation(blank, child: false), isFalse);
    expect(SchoolPortal.psp.allowsNavigation(blank, child: true), isFalse);
    expect(portal.allows(blank), isFalse);
    for (final url in ['https://sdms.udiseplus.gov.in/one-view/dashboard',
      'https://auth.udiseplus.gov.in/login']) {
      expect(portal.allowsNavigation(Uri.parse(url), child: true), isTrue);
    }
    for (final url in ['javascript:void(0)', 'about:blank?redirect=1',
      'https://sdms.udiseplus.gov.in.example.org/', 'intent://outside']) {
      expect(portal.allowsNavigation(Uri.parse(url), child: true), isFalse);
    }
  });

  test('Student module redirects use HTTPS and keep SSO details private', () {
    const portal = SchoolPortal.udise;
    final link = Uri.parse('http://sdms.udiseplus.gov.in/p2/?code=private#state');
    expect(portal.secureRedirect(link),
        Uri.parse('https://sdms.udiseplus.gov.in/p2/?code=private#state'));
    expect(portal.blockedDestination(link), 'http://sdms.udiseplus.gov.in');
    expect(portal.blockedDestination(Uri.parse('intent://secret#token')), 'intent: link');
    expect(portal.secureRedirect(Uri.parse('http://udiseplus.gov.in.example.org')), isNull);
    expect(portal.secureRedirect(Uri.parse('http://sdms.udiseplus.gov.in:9090')), isNull);
    expect(portal.allowsNavigation(Uri.parse('about:blank#start'), child: true), isTrue);
    expect(SchoolPortal.psp.secureRedirect(link), isNull);
  });

  testWidgets('Both logins fit on narrow school cards', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 210, child: PortalButtons(onOpen: (_) {})),
      ),
    ));
    expect(find.text('PSP Login'), findsOneWidget);
    expect(find.text('UDISE+ Login'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
