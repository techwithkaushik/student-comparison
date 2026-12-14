import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/services/native_psp_xls_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('student_comparison/psp_parser');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('NativePspXlsParser', () {
    test('sends report bytes to the native parser and decodes rows', () async {
      final report = Uint8List.fromList([1, 2, 3]);
      var invoked = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        invoked = true;
        expect(call.method, 'parsePspXlsToJson');
        expect(call.arguments, report);
        return jsonEncode([
          {'Student NIC ID': 'NIC-001', 'Student Name': 'A'},
          {'Student NIC ID': 'NIC-002', 'Student Name': 'B'},
        ]);
      });

      final rows = await NativePspXlsParser(channel: channel)
          .parseReport(report);

      expect(invoked, isTrue);
      expect(rows, [
        {'Student NIC ID': 'NIC-001', 'Student Name': 'A'},
        {'Student NIC ID': 'NIC-002', 'Student Name': 'B'},
      ]);
    });

    test('rejects empty report before calling the platform channel', () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        invoked = true;
        return '[]';
      });

      await expectLater(
        NativePspXlsParser(channel: channel).parseReport(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
      expect(invoked, isFalse);
    });

    test('rejects empty native response', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => '  ');

      await expectLater(
        NativePspXlsParser(channel: channel)
            .parseReport(Uint8List.fromList([1])),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects malformed JSON and non-array JSON', () async {
      for (final response in ['not-json', '{"Student NIC ID":"NIC-001"}']) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => response);

        await expectLater(
          NativePspXlsParser(channel: channel)
              .parseReport(Uint8List.fromList([1])),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('propagates native platform errors without returning partial rows',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(
          code: 'PSP_PARSER_UNAVAILABLE',
          message: 'Native parser is not packaged.',
        );
      });

      await expectLater(
        NativePspXlsParser(channel: channel)
            .parseReport(Uint8List.fromList([1])),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'PSP_PARSER_UNAVAILABLE',
          ),
        ),
      );
    });

    test('rejects a row that is not a JSON object', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => '[{"Student NIC ID":"NIC-001"}, 7]');

      await expectLater(
        NativePspXlsParser(channel: channel)
            .parseReport(Uint8List.fromList([1])),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
