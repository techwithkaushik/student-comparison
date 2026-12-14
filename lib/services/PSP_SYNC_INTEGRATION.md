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