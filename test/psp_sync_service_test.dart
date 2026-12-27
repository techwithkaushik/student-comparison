import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/services/psp_sync_service.dart';

void main() {
  group('PspSyncService', () {
    test('replaces rows only after a non-empty report is parsed and validated',
        () async {
      var replaceCalls = 0;
      List<Map<String, dynamic>>? savedRows;
      final service = PspSyncService(
        downloadReport: () async => Uint8List.fromList([1, 2, 3]),
        parseReport: (bytes) async {
          expect(bytes, [1, 2, 3]);
          return [
            {'Student NIC ID': 'NIC-001', 'Student Name': 'A'},
            {'Student NIC ID': 'NIC-002', 'Student Name': 'B'},
          ];
        },
        replaceRows: (rows) async {
          replaceCalls++;
          savedRows = rows;
        },
      );

      final count = await service.sync();

      expect(count, 2);
      expect(replaceCalls, 1);
      expect(savedRows, hasLength(2));
    });

    test('does not replace existing rows when download is empty', () async {
      var replaceCalls = 0;
      final service = PspSyncService(
        downloadReport: () async => Uint8List(0),
        parseReport: (_) async => [
          {'Student NIC ID': 'NIC-001'},
        ],
        replaceRows: (_) async {
          replaceCalls++;
        },
      );

      await expectLater(service.sync(), throwsA(isA<PspSyncException>()));
      expect(replaceCalls, 0);
    });

    test('does not replace existing rows when download fails', () async {
      var replaceCalls = 0;
      final service = PspSyncService(
        downloadReport: () async => throw StateError('HTTP 403'),
        parseReport: (_) async => [],
        replaceRows: (_) async {
          replaceCalls++;
        },
      );

      await expectLater(service.sync(), throwsA(isA<StateError>()));
      expect(replaceCalls, 0);
    });

    test('does not replace existing rows when native parsing fails', () async {
      var replaceCalls = 0;
      final service = PspSyncService(
        downloadReport: () async => Uint8List.fromList([1, 2]),
        parseReport: (_) async => throw FormatException('Invalid report'),
        replaceRows: (_) async {
          replaceCalls++;
        },
      );

      await expectLater(service.sync(), throwsA(isA<FormatException>()));
      expect(replaceCalls, 0);
    });

    test('does not replace existing rows for an empty parsed report', () async {
      var replaceCalls = 0;
      final service = PspSyncService(
        downloadReport: () async => Uint8List.fromList([1]),
        parseReport: (_) async => <Map<String, dynamic>>[],
        replaceRows: (_) async {
          replaceCalls++;
        },
      );

      await expectLater(service.sync(), throwsA(isA<PspSyncException>()));
      expect(replaceCalls, 0);
    });

    test('does not replace existing rows when NIC IDs are missing or repeated',
        () async {
      for (final rows in [
        <Map<String, dynamic>>[
          {'Student Name': 'Missing NIC'},
        ],
        <Map<String, dynamic>>[
          {'Student NIC ID': 'NIC-001'},
          {'Student NIC ID': 'NIC-001'},
        ],
      ]) {
        var replaceCalls = 0;
        final service = PspSyncService(
          downloadReport: () async => Uint8List.fromList([1]),
          parseReport: (_) async => rows,
          replaceRows: (_) async {
            replaceCalls++;
          },
        );

        await expectLater(service.sync(), throwsA(isA<PspSyncException>()));
        expect(replaceCalls, 0);
      }
    });
  });
}
