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
- The repository keeps its Android Gradle and host-activity source templates
  under `files/`. The Android CI workflow generates the Flutter Android
  scaffold, copies `files/build.gradle.kts`, `files/proguard-rules.pro`, and
  `files/MainActivity.java` into the generated project, then verifies that
  CMake and the JNI bridge are wired before building.
- The C++ parser searches for the actual header row containing the exact
  `Student NIC ID` field instead of assuming the first HTML table row is the
  header. It skips rows with a different cell count, empty NIC IDs, and repeated
  page headers. This is intentionally conservative to prevent malformed rows
  from reaching the SQLite replacement step.
- JSON string encoding escapes non-ASCII UTF-8 code points as JSON Unicode
  escapes (including surrogate pairs), because JNI `NewStringUTF` expects
  Modified UTF-8 rather than arbitrary UTF-8. This preserves Hindi and other
  Unicode student names through the native-to-Dart bridge; invalid UTF-8 bytes
  are replaced with U+FFFD.
- `test/native_psp_xls_parser_test.dart` covers the Dart MethodChannel adapter,
  including byte forwarding, JSON shape validation, empty input, and native
  platform errors. The GitHub Actions workflow has passed this test suite along
  with `flutter analyze`, the other Flutter tests, and the ARM32 release build.
- The parser currently handles HTML-table `.xls` reports with `tr`, `td`, and
  `th` cells; it is not a general binary Excel XLS/XLSX parser. The authenticated
  PSP report response and its exact header spelling still need verification
  against a real portal session before production sync can be enabled.


## Native parser hardening and host tests

The HTML parser now decodes decimal and hexadecimal numeric character
references into UTF-8 before JSON escaping. Valid Unicode scalar values,
including Hindi characters such as `&#2361;` and `&#x939;`, are preserved;
surrogate code points and out-of-range references remain literal rather than
being converted into invalid UTF-8. Empty or duplicate normalized column
headings cause the report to be rejected, preventing ambiguous JSON keys from
silently overwriting fields. Header matching collapses embedded
whitespace, so a header split by an HTML `<br>` can still match
`Student NIC ID`. Basic HTML line/block boundaries (`br`, closing
`div`, `p`, `li`, and `tr`) are retained as spaces to avoid joining
neighboring words.

A host-side C++ regression test lives at
`test/native_psp_xls_parser_host_test.cpp`. It compiles the same single
`.cpp` implementation with the JNI wrapper disabled and checks decimal and
hex Unicode entities, split headers, line-break spacing, and invalid Unicode
references. The Android workflow runs this host test before Flutter setup.
This provides a real C++ parser check without requiring an Android device;
the full Android NDK build and authenticated PSP report compatibility still
need their own CI/device and portal verification.
