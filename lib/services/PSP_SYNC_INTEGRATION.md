# School portal reports

Open PSP from the school card or comparison menu. Request the full Student Entry Report. Android WebView passes download URLs to the app. The app can fetch a direct HTTPS GET on the official host using the current WebView cookies, or read a same-origin blob. Redirects are disabled for the download request. If the server requires a form POST or a one-time URL, use **Sync XLS file** with a previously downloaded report.

The Android JNI parser converts HTML-table XLS bytes to JSON in memory. It requires a Student NIC ID header. Binary Excel and XLSX files are unsupported. PspSyncService checks for empty reports and missing or duplicate NIC IDs before the school confirmation dialog.

Check the school and count carefully. The parser skips school metadata above the table. Confirming stores the latest XLS in app-private storage before the SQLite replacement transaction. A database failure can leave the new file alongside the previous database rows. Deleting a school removes its saved XLS.

UDISE+ supports the same download flow for student JSON. Use **Sync open JSON** on a page displaying raw JSON or **Sync JSON file** for a local export. Supply a complete student array or an array under data, result or content. Rows require studentId and studentName. The app checks school codes when present and rejects duplicate IDs, duplicate nonempty PENs and explicit multi-page responses. It cannot identify every partial export. Confirming replaces all UDISE students in that school.

Both flows have a 24 MiB report limit. Neither flow automatically collects background API responses. Live portal testing requires an authorized school session.
