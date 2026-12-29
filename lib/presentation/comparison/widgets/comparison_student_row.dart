import 'package:flutter/material.dart';

import '../../../matching/models.dart';
import '../../../matching/normalizers.dart';
import '../../../matching/shared_fields.dart';
import 'comparison_details_dialog.dart';

import 'field_text.dart';
import 'review_dialog.dart';
import 'profile_badges.dart';

class ComparisonStudentRow extends StatelessWidget {
  final ComparisonRow row;
  final bool hasRemark;
  final String statusText;
  final Color statusColor;
  final Future<void> Function(Set<String>) saveReview;
  final String remark;
  final VoidCallback onRemarkTap;
  final VoidCallback? onPspEdit;
  final bool hasPspDraft;

  const ComparisonStudentRow({
    super.key,
    required this.row,
    required this.hasRemark,
    required this.statusText,
    required this.statusColor,
    required this.saveReview,
    required this.remark,
    required this.onRemarkTap,
    this.onPspEdit,
    this.hasPspDraft = false,
  });

  void _openDetails(BuildContext context, String side, {ProfilePart? section}) {
    showDialog<void>(
      context: context,
      builder: (_) => ComparisonDetailsDialog(row: row, side: side, section: section),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ComparisonColors(context);
    final scheme = Theme.of(context).colorScheme;
    final p = row.psp;
    final u = row.udise;
    final apaarId = _rawValue(u?.raw, const ['apaarId', 'APAAR ID', 'APAAR Id', 'apaar_id']);
    final status = u?.raw['apaarIdStatusDesc']?.toString().trim().toUpperCase() ?? '';
    final code = u?.raw['apaarIdStatus']?.toString().trim() ?? '';
    final idDigits = apaarId?.replaceAll(RegExp(r'[\s-]'), '') ?? '';
    final generated = RegExp(r'^[0-9]{12}$').hasMatch(idDigits) &&
        idDigits != '000000000000' &&
        (status.isEmpty ? code.isEmpty || code == '1' : status == 'GENERATED');
    final fields = p != null && u != null ? sharedFields(p,u).toList() : <SharedField>[];
    final checks = headerChecks(row);
    final sr = checks[0], rte = checks[1], date = checks[2];
    final rteText = rte.rteBadge;
    final report = fieldAgreement(row, fields: fields, checks: checks);
    bool red(HeaderCheck item) => item.problem && !row.ignored.contains(item.reason);
    final fee = row.fee;
    final canReview = row.issues.isNotEmpty && u != null;

    final different = hasReportMismatch(row);
    final badge = different ? colors.error :
        statusText == 'MATCHED' ? colors.udise : statusColor;
    return Card(
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: 4),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.rule, width: .8),
      ),
      child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
            color: colors.mint,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: !canReview ? null : () async {
                    final next = await showFieldReview(context,row);
                    if (!context.mounted || next == null) return;
                    try {
                      await saveReview(next);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not save ignored fields')));
                      }
                    }
                  },
                  child:Container(
                    decoration: BoxDecoration(
                      color: different ? colors.rose : badge.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    padding:const EdgeInsets.symmetric(vertical:4,horizontal:5),
                    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      Text(hasReportMismatch(row) ? 'Mismatch ▾' :
                          row.ignored.isNotEmpty ? 'Ignored ▾' : statusText == 'MATCHED' ? 'Matched' : statusText,
                        style:TextStyle(fontSize:10,fontWeight:FontWeight.w900,
                          color:badge)),
                      Text(report.percent,style:TextStyle(fontSize:9,fontWeight:FontWeight.w900,color:badge)),
                    ])),
                ),
                const SizedBox(width:8),
                Expanded(flex:3,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Wrap(spacing:8,children:[
                    Text('SR: ${sr.value}',style:TextStyle(fontSize:12,
                      fontWeight:FontWeight.w800,color:red(sr)?colors.error:scheme.onSurface)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            color: red(rte) ? colors.rose : colors.rteFill,
                          ),
                          child: Text(rteText, style: TextStyle(fontSize: 10,
                            fontWeight: FontWeight.w900, color: red(rte) ? colors.error : scheme.onSurface)),
                        ),
                        if (generated) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: colors.successFill,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text('APAAR', style: TextStyle(
                              color: colors.success, fontSize: 10, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ]),
                    ),
                  ]),
                  Text('Admission: ${date.value}',style:TextStyle(
                      fontSize:12,fontWeight:FontWeight.w600,color:red(date)?colors.error:scheme.onSurface)),
                  if (u != null) ProfileBadges(
                    student: u.raw,
                    onOpen: (part) => _openDetails(context, 'UDISE', section: part),
                  ),
                ])),
                if (remark.isNotEmpty)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Text(
                        remark,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 7.5, fontStyle: FontStyle.italic, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                if (p != null && onPspEdit != null)
                  IconButton(
                    tooltip: hasPspDraft ? 'Edit prepared PSP draft' : 'Edit PSP draft',
                    visualDensity: VisualDensity.compact,
                    onPressed: onPspEdit,
                    icon: Icon(hasPspDraft ? Icons.edit_note_rounded : Icons.edit_outlined, size: 18, color: scheme.primary),
                  ),
                IconButton(
                  tooltip: hasRemark ? 'Edit' : 'Add',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemarkTap,
                  icon: Icon(
                    hasRemark ? Icons.edit_note_rounded : Icons.add_comment_outlined,
                    size: 18,
                    color: hasRemark ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (fee != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: colors.line(row.diffs.contains(fee.reason)),
              child: Wrap(spacing: 12, runSpacing: 3, children: [
                Text('RTE fee · Class ${fee.grade}', style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 11, color: colors.label)),
                Text('School ${fee.schoolText}', style: TextStyle(fontSize: 11,
                    color: colors.psp, fontWeight: FontWeight.w700)),
                Text('UDISE+ ${fee.udiseText}', style: TextStyle(fontSize: 11,
                    color: row.diffs.contains(fee.reason) ? colors.error : colors.udise,
                    fontWeight: FontWeight.w700)),
              ]),
            ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 7, vertical: colors.spacing),
            color: colors.header,
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text('FIELD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: colors.onHeader)),
                ),
                Expanded(
                  flex: 3,
                  child: ComparisonClickableHeader(
                    title: 'PSP',
                    subtitle: 'Correct Data',
                    color: colors.onHeader,
                    onTap: () => _openDetails(context, 'PSP'),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 3,
                  child: ComparisonClickableHeader(
                    title: 'UDISE',
                    subtitle: 'Current Data',
                    color: colors.onHeader,
                    onTap: () => _openDetails(context, 'UDISE'),
                  ),
                ),
              ],
            ),
          ),
          for (final (index, fieldRow) in <Widget>[
            ComparisonFieldRow(
              label: 'Name',
              psp: p?.studentName,
              udise: u?.studentName,
              mismatch: row.diffs.contains('NAME_MISMATCH'),
            ),
            ComparisonFieldRow(label: 'DOB', psp: p?.dob, udise: u?.dob, mismatch: row.diffs.contains('DOB_MISMATCH')),
            ComparisonFieldRow(label: 'Class', psp: p?.classCanonValue, udise: u?.classDesc.isNotEmpty == true ? u?.classDescCanon : u?.classIdCanon, mismatch: row.diffs.contains('CLASS_MISMATCH')),
            PenApaarFieldRow(
              psp: p?.nicId,
              pen: u?.studentCodeNat,
              apaarId: apaarId,
            ),
            ComparisonFieldRow(label: 'Father', psp: p?.fatherName, udise: u?.fatherName, mismatch: row.diffs.contains('FATHER_MISMATCH')),
            ComparisonFieldRow(label: 'Mother', psp: p?.motherName, udise: u?.motherName, mismatch: row.diffs.contains('MOTHER_MISMATCH')),
            ComparisonFieldRow(label: 'Gender', psp: p?.genderNormValue, udise: _genderLabel(u?.gender), mismatch: row.diffs.contains('GENDER_MISMATCH')),
            ComparisonFieldRow(label: 'Category', psp: p?.categoryNorm, udise: u?.categoryNorm, mismatch: row.diffs.contains('CATEGORY_MISMATCH')),
            ComparisonFieldRow(label: 'Religion', psp: p?.religionNormValue, udise: udiseReligion(row), mismatch: row.diffs.contains('RELIGION_MISMATCH')),
            ComparisonFieldRow(label: 'Mobile', psp: p?.mobile, udise: u?.mobile, mismatch: row.diffs.contains('MOBILE_MISMATCH')),
            AadhaarPreviewRow(row: row),
            for (final field in fields.where((f)=>!headerKeys.contains(canonicalField(f.udiseKey))))
                ComparisonFieldRow(
                  label: field.label,
                  psp: field.psp,
                  udise: field.udise,
                  mismatch: row.diffs.contains(field.reason),
                ),
          ].indexed)
            ColoredBox(
              color: index.isEven ? colors.surface : colors.mint,
              child: fieldRow,
            ),
        ],
      ),
    );
  }

  static String? _rawValue(Map<String, dynamic>? raw, List<String> keys) {
    if (raw == null) return null;
    for (final key in keys) {
      final value = raw[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  static String _genderLabel(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v == '1' || v == 'MALE' || v == 'M') return 'MALE';
    if (v == '2' || v == 'FEMALE' || v == 'F') return 'FEMALE';
    return value ?? '—';
  }
}

class PenApaarFieldRow extends StatelessWidget {
  final String? psp;
  final String? pen;
  final String? apaarId;

  const PenApaarFieldRow({
    super.key,
    required this.psp,
    required this.pen,
    required this.apaarId,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ComparisonColors(context);

    final p = (psp ?? '').trim().isEmpty ? '—' : psp!.trim();
    final penValue = (pen ?? '').trim().isEmpty ? '—' : pen!.trim();
    final apaarValue = (apaarId ?? '').trim();
    final style = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      color: colors.udise,
    );

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7, vertical: colors.spacing),
      decoration: colors.line(false),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'NIC ID / PEN',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: colors.label,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(color: colors.psp)),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(penValue, maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
                if (apaarValue.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(apaarValue, maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      fontSize: 9,
                      color: colors.udise,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AadhaarPreviewRow extends StatelessWidget {
  final ComparisonRow row;

  const AadhaarPreviewRow({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    final colors = ComparisonColors(context);

    final pLast4 = row.psp?.aadhaarLast4.trim() ?? '';
    final uLast4 = row.udise?.uuidLast4.trim() ?? '';
    final p = row.psp == null
        ? '—'
        : (pLast4.isEmpty ? 'Not Found' : maskedAadhaar(pLast4));
    final u = row.udise == null
        ? '—'
        : (uLast4.isEmpty ? 'Not Found' : maskedAadhaar(uLast4));
    final status = row.udise?.uuidStatus.trim() ?? '';
    final verified = status == '1';
    final hasStatus = status == '0' || status == '1' || status == '2';
    final mismatch = row.diffs.contains('AADHAAR_MISMATCH');

    final valueStyle = TextStyle(
      fontSize: 9.5,
      fontWeight: mismatch ? FontWeight.w800 : FontWeight.w600,
      color: mismatch ? colors.error : colors.udise,
    );

    return Container(
      padding: EdgeInsets.fromLTRB(mismatch ? 4.5 : 7, colors.spacing, 7, colors.spacing),
      decoration: colors.line(mismatch),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'Aadhaar',
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: colors.label,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(p, maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: valueStyle.copyWith(color: mismatch ? colors.error : colors.psp),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(u, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: valueStyle,
                      ),
                    ),
                    if (hasStatus) ...[
                      const SizedBox(width: 4),
                      Text(
                        verified ? '✓' : '✗',
                        style: TextStyle(
                          fontSize: 10,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          color: verified ? colors.success : colors.error,
                        ),
                      ),
                    ],
                  ],
                ),
                if (row.udise?.nameAsUuid.trim().isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      row.udise!.nameAsUuid,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        color: colors.udise,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ComparisonFieldRow extends StatelessWidget {
  final String label; final String? psp; final String? udise; final bool mismatch;
  const ComparisonFieldRow({super.key, required this.label, required this.psp, required this.udise, this.mismatch = false});
  @override
  Widget build(BuildContext context) {
    final colors = ComparisonColors(context);

    final p = (psp ?? '').trim().isEmpty ? '—' : psp!.trim();
    final u = (udise ?? '').trim().isEmpty ? '—' : udise!.trim();
    final style = TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: colors.udise);
    return Container(padding: EdgeInsets.fromLTRB(mismatch ? 4.5 : 7, colors.spacing, 7, colors.spacing), decoration: colors.line(mismatch),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 2, child: Text(label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: colors.label))),
        Expanded(flex: 3, child: Text(p, maxLines: colors.compact ? 1 : 3, overflow: TextOverflow.ellipsis, style: mismatch ? style.copyWith(fontWeight: FontWeight.w800, color: colors.error) : style.copyWith(color: colors.psp))),
        Expanded(flex: 3, child: Text(u, maxLines: colors.compact ? 1 : 3, overflow: TextOverflow.ellipsis, style: mismatch ? style.copyWith(fontWeight: FontWeight.w800, color: colors.error) : style)),
      ]));
  }
}
