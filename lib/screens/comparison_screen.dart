import 'appearance_screen.dart';
import '../services/native_psp_xls_parser.dart';
import '../services/portal_reports.dart';
import '../student_features.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/comparison_bloc.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../matching/models.dart';
import '../presentation/comparison/widgets/comparison_student_row.dart';
import '../presentation/comparison/widgets/comparison_summary.dart';
import '../printing/native_print_service.dart';
import '../printing/student_print_dialog.dart';

String expectedSourceJsonFileName({required bool psp, required String code}) {
  final normalizedCode = psp ? code.trim().toLowerCase() : code.trim();
  return '${psp ? 'psp_' : 'udise_'}$normalizedCode.json';
}

class ComparisonDashboardScreen extends StatefulWidget {
  final List<ComparisonRow> initialRows;
  final String schoolName;

  const ComparisonDashboardScreen({super.key, this.initialRows = const <ComparisonRow>[], this.schoolName = 'Comparison'});

  @override
  State<ComparisonDashboardScreen> createState() => _ComparisonDashboardScreenState();
}

class _ComparisonDashboardScreenState extends State<ComparisonDashboardScreen> {
  ComparisonBloc get _bloc => context.read<ComparisonBloc>();
  final TextEditingController _searchController = TextEditingController();
  final Map<String, Map<String, String>> _pspDrafts = <String, Map<String, String>>{};
  Timer? _searchDebounce;
  String? _importedSchool;

  List<ComparisonRow> get _rows => _bloc.state.rows;
  bool get _loadingData => _bloc.state.status == ComparisonStatus.loading || _bloc.state.status == ComparisonStatus.initial;
  String? get _dataError => _bloc.state.error;
  String get _classFilter => _bloc.state.classFilter;
  bool get _searchActive => _bloc.state.searchActive;
  Set<String> get _remarkKeys => _bloc.state.remarkKeys;

  @override
  void dispose() { _searchDebounce?.cancel(); _searchController.dispose(); super.dispose(); }

  @override
  void initState() {
    super.initState();
    context.read<ComparisonBloc>().add(ComparisonLoadRequested(initialRows: widget.initialRows));
  }

  Future<List<Map<String, dynamic>>> _decodeJsonRows(Uint8List bytes, String label) async {
    final decoded = jsonDecode(utf8.decode(bytes));
    List<dynamic> rows;
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['data'] is List) {
      rows = decoded['data'] as List;
    } else if (decoded is Map<String, dynamic> && decoded['result'] is List) {
      rows = decoded['result'] as List;
    } else if (decoded is Map<String, dynamic> &&
        decoded['result'] is Map<String, dynamic> &&
        decoded['result']['data'] is List) {
      rows = decoded['result']['data'] as List;
    } else {
      throw Exception('No $label student records found.');
    }
    final out = rows.whereType<Map>().map((r) => Map<String, dynamic>.from(r)).toList();
    if (out.isEmpty) throw Exception('No valid $label student records found.');
    return out;
  }

  Future<void> _importPspXls() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['xls'], withData: true,
      );
      final bytes = result?.files.single.bytes;
      if (bytes == null || !mounted) return;
      final rows = await NativePspXlsParser().parseReport(bytes);
      final profile = await _bloc.getActiveSchoolProfile();
      if (!mounted || profile == null) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Import PSP XLS?'),
          content: Text("Replace PSP records for ${profile['schoolName']} with ${rows.length} students?"),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Import')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await _bloc.importJsonRows(psp: true, rows: rows);
    } catch (e) {
      if (mounted) _bloc.setError('PSP import failed: $e');
    }
  }

  Future<void> _importJson(bool pspImport) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
      if (result == null) return;
      final file = result.files.single;
      final fileName = file.name.trim();
      final profile = await _bloc.getActiveSchoolProfile();
      if (profile == null) throw StateError('Please create and select a school profile before importing JSON.');
      final expectedCode = pspImport ? profile['pspCode']?.toString().trim().toUpperCase() ?? '' : profile['udiseCode']?.toString().trim() ?? '';
      final sourceLabel = pspImport ? 'PSP' : 'UDISE';
      final expectedFileName = expectedSourceJsonFileName(psp: pspImport, code: expectedCode);
      if (fileName.toLowerCase() != expectedFileName.toLowerCase()) throw FormatException('Invalid $sourceLabel file name. Expected "$expectedFileName", but "$fileName" was selected.');
      final bytes = file.bytes;
      if (bytes == null) throw Exception('Unable to read selected JSON file.');
      final schoolDetails = <String, dynamic>{};
      final rows = pspImport
          ? await _decodeJsonRows(bytes, 'PSP')
          : udiseStudents(bytes, expectedCode, schoolDetails: schoolDetails);
      await _bloc.importJsonRows(psp: pspImport, rows: rows, schoolDetails: schoolDetails);
      final name = schoolDetails['schoolName']?.toString().trim() ?? '';
      if (mounted && name.isNotEmpty) setState(() => _importedSchool = name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${rows.length} $sourceLabel students · ${_importedSchool ?? profile['schoolName'] ?? 'selected school'}')));
    } catch (e) {
      if (!mounted) return;
      _bloc.setError('JSON import failed: $e');
    }
  }

  Future<void> _importLegacyRemarks() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['db', 'sqlite', 'sqlite3'], withData: true);
      if (result == null) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw Exception('Unable to read selected SQLite file.');
      final imported = await _bloc.importLegacyRemarks(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(imported == 0 ? 'No matching remarks found in the old database.' : '$imported old remarks imported successfully.')));
    } catch (e) {
      if (!mounted) return;
      _bloc.setError('Old remarks import failed: $e');
    }
  }

  Future<void> _exportCsv() async {
    try {
      final rows = _filteredRows;
      final data = <List<dynamic>>[
        ['Status', 'PSP NIC ID', 'UDISE PEN', 'PSP Name', 'UDISE Name', 'PSP Class', 'UDISE Class', 'DOB PSP', 'DOB UDISE', 'Differences'],
        ...rows.map((r) => [_statusText(r), r.psp?.nicId ?? '', r.udise?.studentCodeNat ?? '', r.psp?.studentName ?? '', r.udise?.studentName ?? '', r.psp?.studyingClass ?? '', r.udise?.classDesc ?? r.udise?.classId ?? '', r.psp?.dob ?? '', r.udise?.dob ?? '', r.diffs.join('; ')]),
      ];
      final bytes = Uint8List.fromList(utf8.encode('﻿${const ListToCsvConverter().convert(data)}'));
      final path = await FilePicker.platform.saveFile(dialogTitle: 'Export comparison CSV', fileName: 'student_comparison.csv', bytes: bytes);
      if (path != null && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV exported successfully.')));
    } catch (e) { if (mounted) _bloc.setError('CSV export failed: $e'); }
  }

  Future<void> _exportSourceJson(bool pspExport) async {
    try {
      final rows = await _bloc.loadSourceRows(psp: pspExport);
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(rows)));
      final profile = await _bloc.getActiveSchoolProfile();
      final code = pspExport ? (profile == null ? '' : profile['pspCode']?.toString().trim() ?? '') : (profile == null ? '' : profile['udiseCode']?.toString().trim() ?? '');
      if (code.isEmpty) throw StateError('No active school profile code is available.');
      final path = await FilePicker.platform.saveFile(dialogTitle: 'Export ${pspExport ? 'PSP' : 'UDISE'} JSON', fileName: expectedSourceJsonFileName(psp: pspExport, code: code), bytes: bytes);
      if (path != null && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('JSON exported successfully.')));
    } catch (e) { if (mounted) _bloc.setError('JSON export failed: $e'); }
  }

  String _key(String value) => value.trim().toUpperCase();
  String _remarkKeyFor(ComparisonRow row) => '${_key(row.psp?.nicId ?? '')}|${_key(row.udise?.studentCodeNat ?? '')}';
  Map<String, dynamic>? _remarkFor(ComparisonRow row) => _bloc.state.remarks[_remarkKeyFor(row)];
  /// Creates an in-memory PSP edit draft. This deliberately does not call the
  /// repository or write to SQLite; only the later portal submission workflow
  /// may send these values to PSP.
  Future<void> _editPspDraft(PspStudent student) async {
    if (!studentEditingEnabled) return;
    const fields = <String, String>{
      'Student Name': 'Student Name',
      'Father Name': 'Father Name',
      'Mother Name': 'Mother Name',
      'DOB': 'DOB',
      'Gender': 'Gender',
      'Studying in Class': 'Studying in Class',
      'Mobile Number': 'Mobile Number',
      'Social Category': 'Social Category',
      'Religion': 'Religion',
    };
    // Reopen an existing draft from its latest in-memory values. For a new
    // draft, fall back to the original PSP row without touching SQLite.
    final existingDraft = _pspDrafts[student.nicId];
    final controllers = <String, TextEditingController>{
      for (final entry in fields.entries)
        entry.key: TextEditingController(
          text: existingDraft?[entry.key] ??
              student.raw[entry.key]?.toString() ??
              _pspFieldValue(student, entry.key),
        ),
    };
    try {
      final draft = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit PSP Student Draft'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in fields.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: controllers[entry.key],
                        textCapitalization: entry.key == 'Student Name' ||
                                entry.key == 'Father Name' ||
                                entry.key == 'Mother Name'
                            ? TextCapitalization.words
                            : TextCapitalization.none,
                        decoration: InputDecoration(
                          labelText: entry.value,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  const Text(
                    'Changes stay in this temporary draft. Local PSP data is not modified.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(
                dialogContext,
                <String, String>{
                  for (final entry in controllers.entries)
                    entry.key: entry.value.text.trim(),
                },
              ),
              icon: const Icon(Icons.save_outlined, size: 17),
              label: const Text('Prepare Draft'),
            ),
          ],
        ),
      );
      if (draft == null || !mounted) return;
      // Keep the prepared values in screen memory only. They are discarded when
      // this screen is closed and never written to SQLite.
      setState(() => _pspDrafts[student.nicId] = Map<String, String>.from(draft));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PSP draft prepared in memory. SQLite data remains unchanged; portal submission is not enabled yet.'),
          duration: Duration(seconds: 4),
        ),
      );
    } finally {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  String _pspFieldValue(PspStudent student, String key) {
    switch (key) {
      case 'Student Name': return student.studentName;
      case 'Father Name': return student.fatherName;
      case 'Mother Name': return student.motherName;
      case 'DOB': return student.dob;
      case 'Gender': return student.gender;
      case 'Studying in Class': return student.studyingClass;
      case 'Mobile Number': return student.mobile;
      case 'Social Category': return student.socialCategory;
      case 'Religion': return student.religion;
      default: return '';
    }
  }

  Future<void> _editRemark(ComparisonRow row) async {
    final existing = _remarkFor(row);
    final controller = TextEditingController(text: existing?['remark']?.toString() ?? '');
    try {
      final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Remark', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: TextField(controller: controller, autofocus: true, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Remark', hintText: 'Enter remark...', border: OutlineInputBorder(), alignLabelWithHint: true)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, true), icon: const Icon(Icons.save_rounded, size: 17), label: const Text('Save')),
        ],
      ));
      if (saved != true) return;
      final text = controller.text.trim();
      if (!mounted) return;
      if (text.isEmpty) {
        await _bloc.deleteRemark(row);
      } else {
        await _bloc.saveRemark(row: row, remark: text);
      }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Remark update failed: $e'))); }
    finally { controller.dispose(); }
  }

  bool _hasRemark(ComparisonRow row) => _remarkKeys.contains(_remarkKeyFor(row));
  List<ComparisonRow> get _filteredRows => _bloc.state.filteredRows;
  Set<String> get _classes => _bloc.state.classes;

  String _statusText(ComparisonRow row) {
    switch (row.type) {
      case MatchType.matched: return 'MATCHED';
      case MatchType.mismatch: return 'MISMATCH';
      case MatchType.possibleMatch: return 'REVIEW';
      case MatchType.notInUdise: return 'PSP ONLY';
      case MatchType.notInPsp: return 'UDISE ONLY';
    }
  }

  Color _statusColor(BuildContext context, ComparisonRow row) {
    final scheme = Theme.of(context).colorScheme;
    switch (row.type) {
      case MatchType.matched: return scheme.primary;
      case MatchType.mismatch: return scheme.error;
      case MatchType.possibleMatch: return scheme.brightness == Brightness.dark ? Colors.amber : Colors.orange.shade900;
      case MatchType.notInUdise:
      case MatchType.notInPsp: return scheme.tertiary;
    }
  }

  Future<void> _printReport() async {
    try {
      final profile = await _bloc.getActiveSchoolProfile();
      if (profile == null) throw StateError('Please select a school profile before printing.');
      final settings = await NativePrintService.loadSettings();
      if (!mounted) return;
      await showStudentPrintDialog(context, rows: _filteredRows, schoolName: profile['schoolName']?.toString() ?? widget.schoolName, pspCode: profile['pspCode']?.toString() ?? '', udiseCode: profile['udiseCode']?.toString() ?? '', settings: settings);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Print setup failed: $e')));
    }
  }

  Future<void> _printPageSetup() async {
    try {
      final current = await NativePrintService.loadSettings();
      if (!mounted) return;
      await showPrintPageSetup(context, initial: current);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Print page setup failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<ComparisonBloc, ComparisonState>(
        builder: (context, state) {
          final filtered = _filteredRows;
          final classes = _classes.toList()..sort((a, b) {
            final ai = int.tryParse(a) ?? 99;
            final bi = int.tryParse(b) ?? 99;
            if (ai != bi) return ai.compareTo(bi);
            return a.compareTo(b);
          });

          return Scaffold(
            appBar: AppBar(
              toolbarHeight: 52,
              titleSpacing: 14,
              title: _searchActive ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (value) {
                  _searchDebounce?.cancel();
                  _searchDebounce = Timer(const Duration(milliseconds: 180), () { if (mounted) _bloc.setSearch(value); });
                },
                decoration: const InputDecoration(hintText: 'Search name, NIC, PEN...', border: InputBorder.none, isDense: true),
              ) : Text(_importedSchool ?? widget.schoolName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              actions: [
                if (!_searchActive) Center(child: Padding(padding: const EdgeInsets.only(right: 2), child: Text('${filtered.length}/${_rows.length}', style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)))),
                IconButton(tooltip: _searchActive ? 'Close search' : 'Search', icon: Icon(_searchActive ? Icons.close_rounded : Icons.search_rounded), onPressed: () {
                  _searchDebounce?.cancel();
                  final wasActive = _searchActive;
                  _bloc.setSearchActive(!wasActive);
                  if (wasActive) { _searchController.clear(); _bloc.setSearch(''); }
                }),
                const AppearanceSettingsButton(),
                PopupMenuButton<String>(
                  tooltip: 'Comparison options',
                  onSelected: (value) {
                    switch (value) {
                      case 'settings': openSettings(context); break;
                      case 'import_xls': _importPspXls(); break;
                      case 'import_psp': _importJson(true); break;
                      case 'import_udise': _importJson(false); break;
                      case 'import_legacy_remarks': _importLegacyRemarks(); break;
                      case 'export_csv': _exportCsv(); break;
                      case 'export_psp': _exportSourceJson(true); break;
                      case 'export_udise': _exportSourceJson(false); break;
                      case 'print_setup': _printPageSetup(); break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'settings', child: Text('Settings')),
                    const PopupMenuDivider(),
                    const PopupMenuItem(value: 'import_xls', child: Text('Import PSP XLS')),
                    const PopupMenuItem(value: 'import_psp', child: Text('Import PSP JSON')),
                    const PopupMenuItem(value: 'import_udise', child: Text('Import UDISE JSON')),
                    if (!kIsWeb) const PopupMenuItem(value: 'import_legacy_remarks', child: Text('Import remarks from old database')),
                    const PopupMenuDivider(),
                    const PopupMenuItem(value: 'export_csv', child: Text('Export comparison CSV')),
                    const PopupMenuItem(value: 'export_psp', child: Text('Export PSP JSON')),
                    const PopupMenuItem(value: 'export_udise', child: Text('Export UDISE JSON')),
                    if (!kIsWeb) const PopupMenuItem(value: 'print_setup', child: Text('Print Page Setup')),
                  ],
                ),
              ],
            ),
            body: Column(
              children: [
                if (_loadingData) const LinearProgressIndicator(minHeight: 2),
                if (_dataError != null) Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0), child: Text(_dataError!, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.error))),
                if (_loadingData && _rows.isEmpty)
                  const Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3)), SizedBox(height: 14), Text('Loading comparison data...')])) )
                else ...[
                  ConstrainedBox(
                      constraints: BoxConstraints(maxHeight:
                          (MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom) * .42),
                      child: SingleChildScrollView(
                        primary: false,
                        child: ComparisonSummarySection(
                          sourceFilter: state.sourceFilter,
                          classFilter: _classFilter,
                          statusFilters: state.statusFilters,
                          diffFilters: state.diffFilters,
                          apaarStatusFilters: state.apaarStatusFilters,
                          aadhaarStatusFilters: state.aadhaarStatusFilters,
                          classes: classes,
                          apaarStatusOptions: _bloc.apaarStatusOptions,
                          aadhaarStatusOptions: _bloc.aadhaarStatusOptions,
                          mismatchDiffOptions: _bloc.mismatchDiffOptions,
                          apaarStatusLabel: _bloc.apaarStatusLabel,
                          aadhaarStatusLabel: _bloc.aadhaarStatusLabel,
                          mismatchDiffLabel: _bloc.mismatchDiffLabel,
                          onSourceChanged: _bloc.setSourceFilter,
                          onStatusToggle: _bloc.toggleStatusFilter,
                          onApaarToggle: _bloc.toggleApaarStatusFilter,
                          onAadhaarToggle: _bloc.toggleAadhaarStatusFilter,
                          onClassChanged: _bloc.setClassFilter,
                          onDiffToggle: (value) {
                            final next = <String>{...state.diffFilters};
                            if (!next.add(value)) next.remove(value);
                            _bloc.setDiffFilters(next);
                          },
                          onClearFilters: () {
                            _bloc.setSourceFilter('ALL');
                            _bloc.setDiffFilters(const <String>{});
                            for (final value in List<String>.from(state.statusFilters)) {
                              _bloc.toggleStatusFilter(value);
                            }
                            for (final value in List<String>.from(state.apaarStatusFilters)) {
                              _bloc.toggleApaarStatusFilter(value);
                            }
                            for (final value in List<String>.from(state.aadhaarStatusFilters)) {
                              _bloc.toggleAadhaarStatusFilter(value);
                            }
                            _bloc.setClassFilter('');
                          },
                          onPrint: _printReport,
                        ),
                      ),
                    ),
                  Expanded(
                    child: filtered.isEmpty ? const Center(child: Text('No students found', style: TextStyle(fontSize: 14))) : SelectionArea(
                      child: ListView.builder(
                        addAutomaticKeepAlives: false,
                        addRepaintBoundaries: true,
                        semanticChildCount: filtered.length,
                        padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final row = filtered[index];
                          return ComparisonStudentRow(
                            key: ValueKey('${row.psp?.nicId ?? ''}|${row.udise?.studentCodeNat ?? ''}'),
                            row: row,
                            hasRemark: _hasRemark(row),
                            statusText: _statusText(row),
                            statusColor: _statusColor(context, row),
                            saveReview: (hidden) => _bloc.saveReview(row,hidden),
                            remark: _remarkFor(row)?['remark']?.toString() ?? '',
                            onRemarkTap: () => _editRemark(row),
                            onPspEdit: !studentEditingEnabled || row.psp == null ? null : () => _editPspDraft(row.psp!),
                            hasPspDraft: row.psp != null && _pspDrafts.containsKey(row.psp!.nicId),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
