import '../../../matching/udise_details.dart';
import 'profile_badges.dart';
import '../../../matching/display_fields.dart';
import 'field_text.dart';

import 'package:flutter/material.dart';

import '../../../matching/models.dart';
import '../../../matching/shared_fields.dart';

class ComparisonClickableHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const ComparisonClickableHeader({super.key, required this.title, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          child: Row(
            children: [
              Icon(Icons.open_in_new_rounded, size: 12, color: color),
              const SizedBox(width: 3),
              Flexible(fit: FlexFit.loose, child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: color)))),
              const SizedBox(width: 3),
              Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color))),
            ],
          ),
        ),
      ),
    );
  }
}

class ComparisonDetailsDialog extends StatelessWidget {
  final ComparisonRow row;
  final String side;

  final ProfilePart? section;

  const ComparisonDetailsDialog({super.key, required this.row, required this.side, this.section});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = ComparisonColors(context);
    final isPsp = side == 'PSP';
    final accent = isPsp ? colors.psp : colors.udise;
    final source = (isPsp ? row.psp?.raw : row.udise?.raw) ?? const <String,dynamic>{};
    final raw = isPsp ? visibleFields(source) : udiseDetails(source);
    if (!isPsp && udiseReligion(row) == 'HINDU' && row.udise?.religionNormValue.isEmpty == true) {
      raw['minorityDesc'] = 'HINDU (PSP · UDISE 7-NA)';
    }
    final extra = <String>{};
    if (row.psp != null && row.udise != null) {
      for (final f in sharedFields(row.psp!,row.udise!)) {
        if (row.diffs.contains(f.reason)) extra.add(isPsp ? f.pspKey : f.udiseKey);
      }
      for (final check in headerChecks(row)) {
        if (!row.diffs.contains(check.reason)) continue;
        final key = raw.keys.where((k)=>canonicalField(k)==check.key).firstOrNull ?? check.key;
        raw.putIfAbsent(key,()=> 'Missing');
        extra.add(key);
      }
    }
    final fee = row.fee;
    if (!isPsp && fee != null) {
      raw['rteAmount'] = fee.udiseText;
      if (row.diffs.contains(fee.reason)) extra.add('rteAmount');
    }
    final groups = isPsp ? detailGroups(raw,source) : udiseGroups(raw,source);
    if (section != null) {
      groups.removeWhere((key, _) => key != section!.title);
      groups.putIfAbsent(section!.title, () => []);
    }
    final columns = MediaQuery.sizeOf(context).width < 300 ||
        MediaQuery.textScalerOf(context).scale(10) > 13 ? 1 : 2;
    final report = fieldAgreement(row);
    final name = isPsp ? row.psp?.studentName : row.udise?.studentName;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: SizedBox(
        width: 900,
        height: MediaQuery.sizeOf(context).height * .90,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 7, 8),
              decoration: BoxDecoration(color: accent.withValues(alpha: .07), border: Border(bottom: BorderSide(color: accent.withValues(alpha: .25)))),
              child: Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: accent.withValues(alpha: .13), borderRadius: BorderRadius.circular(7)),
                  child: Text(side, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: accent))),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name?.trim().isNotEmpty == true ? name! : 'Student Details', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text('${report.summary}  •  ${_statusLabel(row.type)}', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: accent)),
                ])),
                IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            Expanded(child:SelectionArea(child:CustomScrollView(slivers:[
              for (final group in groups.entries) ...[
                SliverToBoxAdapter(child:Padding(
                  padding:const EdgeInsets.fromLTRB(12,12,12,6),
                  child:Text(_heading(group.key, group.value.length),
                    style:TextStyle(fontSize:12,fontWeight:FontWeight.bold,color:accent)))),
                if (group.value.isEmpty)
                  const SliverToBoxAdapter(child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No profile data in this import.'),
                  ))
                else if (!isPsp)
                  SliverList.builder(
                    itemCount: (group.value.length + columns - 1) ~/ columns,
                    itemBuilder: (_, index) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: index.isOdd ? colors.mint : colors.surface,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = index * columns; i < (index + 1) * columns; i++)
                          Expanded(child: i >= group.value.length
                              ? const SizedBox.shrink()
                              : _profileField(context, group.value[i], raw, extra)),
                      ]),
                    ),
                  )
                else
                SliverPadding(padding:const EdgeInsets.symmetric(horizontal:10),
                  sliver:SliverGrid.builder(
                    gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing:7,crossAxisSpacing:7,
                      mainAxisExtent:28+MediaQuery.textScalerOf(context).scale(34)),
                    itemCount:group.value.length,
                    itemBuilder:(_,i) {
                      final key=group.value[i];
                  final mismatch = extra.contains(key) || _isMismatchField(key);
                  final fieldColor = mismatch ? scheme.error : scheme.onSurfaceVariant;
                  final valueColor = mismatch ? colors.error : accent;
                  return Container(
                    padding: const EdgeInsets.fromLTRB(9, 7, 9, 6),
                    decoration: BoxDecoration(
                      color: mismatch
                          ? colors.rose
                          : i.isOdd ? colors.mint : colors.surface,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: mismatch
                            ? scheme.error.withValues(alpha: .55)
                            : scheme.outlineVariant,
                        width: mismatch ? 1.1 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayLabel(key).toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  color: fieldColor,
                                ),
                              ),
                            ),
                            if (mismatch)
                              Icon(
                                Icons.warning_amber_rounded,
                                size: 13,
                                color: scheme.error,
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Text(
                              raw[key]!,

                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                                color: valueColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                })),
              ],
              const SliverToBoxAdapter(child:SizedBox(height:14)),
            ]))),
          ],
        ),
      ),
    );
  }

  String _heading(String title, int count) {
    final part = section;
    if (part != null) return '${part.code} · ${part.heading}';
    final label = '$title  ·  $count';
    if (side == 'PSP') return label;
    final code = ProfilePart.values.firstWhere((p) => p.title == title).code;
    return '$code · $label';
  }

  Widget _profileField(BuildContext context, String key,
      Map<String,String> fields, Set<String> extra) {
    final colors = ComparisonColors(context);
    final mismatch = extra.contains(key) || _isMismatchField(key);
    return Container(
      padding: const EdgeInsets.all(9),
      color: mismatch ? colors.rose : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(udiseLabel(key).toUpperCase(), style: TextStyle(
          fontSize: 10, fontWeight: FontWeight.w600,
          color: mismatch ? colors.error : colors.scheme.onSurfaceVariant,
        )),
        const SizedBox(height: 3),
        Text(fields[key]!, style: TextStyle(
          fontSize: 12, fontWeight: FontWeight.w700,
          color: mismatch ? colors.error : colors.udise,
        )),
      ]),
    );
  }

  bool _isMismatchField(String key) {
    final k = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

    bool anyOf(Set<String> keys, String diff) =>
        keys.contains(k) && row.diffs.contains(diff);

    return anyOf(
          {'studentname', 'name'},
          'NAME_MISMATCH',
        ) ||
        anyOf(
          {'fathername', 'father'},
          'FATHER_MISMATCH',
        ) ||
        anyOf(
          {'mothername', 'mother'},
          'MOTHER_MISMATCH',
        ) ||
        anyOf(
          {'dob', 'dateofbirth'},
          'DOB_MISMATCH',
        ) ||
        anyOf(
          {'mobilenumber', 'primarymobile', 'mobile', 'phonenumber'},
          'MOBILE_MISMATCH',
        ) ||
        anyOf(
          {'gender'},
          'GENDER_MISMATCH',
        ) ||
        anyOf(
          {'studyinginclass', 'classid', 'classdesc'},
          'CLASS_MISMATCH',
        ) ||
        anyOf(
          {'socialcategory', 'socialcategorydesc', 'soccatid'},
          'CATEGORY_MISMATCH',
        ) ||
        anyOf(
          {'religion', 'minorityid', 'minoritydesc'},
          'RELIGION_MISMATCH',
        ) ||
        anyOf(
          {'aadharnumber', 'aadhaarnumber', 'uuid'},
          'AADHAAR_MISMATCH',
        );
  }

  String _statusLabel(MatchType type) {
    switch (type) {
      case MatchType.matched: return hasReportMismatch(row) ? 'FIELD MISMATCH' : 'MATCHED';
      case MatchType.mismatch: return 'MISMATCH';
      case MatchType.possibleMatch: return 'REVIEW';
      case MatchType.notInUdise: return 'PSP ONLY';
      case MatchType.notInPsp: return 'UDISE ONLY';
    }
  }
}
