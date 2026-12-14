# PSP report sync integration

The explicit PSP sync pipeline is split into three injected operations:

1. `downloadReport` obtains the authenticated Student Entry Report bytes.
2. `parseWithNativeCpp` passes those bytes to the Android JNI bridge for the project's C++ `xls_to_json` parser and returns decoded JSON rows.
3. `PspRepository.syncReport` validates the complete result, then calls the existing transactional `replacePspRows` database operation.

Example wiring once the portal session and native parser adapters are available:

```dart
final count = await context.read<PspRepository>().syncReport(
  downloadReport: portalClient.downloadStudentEntryReport,
  parseWithNativeCpp: nativeXlsParser.parseReport,
);
```

Do not call this from a text field listener, student edit action, comparison refresh, or screen build. It is an explicit user-triggered Sync operation only.

Safety behavior:
- Empty report bytes are rejected.
- Empty parsed row lists are rejected.
- Every row must contain a non-empty `Student NIC ID`.
- Duplicate NIC IDs are rejected.
- `AppDatabase.replacePspRows` repeats the empty-list, missing-NIC, and duplicate-NIC checks before deleting any existing rows, protecting direct JSON-import callers too.
- SQLite replacement is invoked only after all rows pass validation.
- `replacePspRows` performs delete and insert work inside one SQLite transaction; a database error rolls the transaction back.

The downloader and native parser adapters are deliberately not stubbed with fake success responses. They must be implemented and tested against a real authenticated PSP account/report before the UI can claim that portal sync works.

## Single-file C++ parser source

The JNI parser implementation is now present at
`android/app/src/main/cpp/psp_xls_to_json.cpp`. It is a self-contained C++17
translation unit: the JNI entry point and parsing helpers are defined in this
one file, so a separate project `.h` file is not required. Its JNI entry point
accepts the downloaded report bytes and returns a JSON string. A matching
`CMakeLists.txt` defines the shared-library target `psp_xls_parser`.

Android bridge status:
- `MainActivity` now exposes the `student_comparison/psp_parser` MethodChannel
  method `parsePspXlsToJson` and loads `psp_xls_parser` when that library is
  packaged. If the library is absent, the app remains launchable and the
  channel returns `PSP_PARSER_UNAVAILABLE` instead of crashing.
- `NativePspXlsParser.parseReport` in
  `lib/services/native_psp_xls_parser.dart` sends the report bytes to Android,
  decodes the returned JSON, and rejects malformed top-level/row structures.
- The Android app Gradle/CMake integration is still outstanding. The current
  repository tree has no active `android/app/build.gradle(.kts)` or Android
  Gradle settings files; `files/build.gradle.kts` is only a loose backup and
  must not be assumed to participate in builds. Until the real Android project
  Gradle structure is restored and the CMake target is wired, the bridge will
  report that the native library is unavailable.
- The parser currently handles HTML-table `.xls` reports with `tr`, `td`, and
  `th` cells; it is not a general binary Excel XLS/XLSX parser. Verify the
  actual portal response format and column headers before production sync.
