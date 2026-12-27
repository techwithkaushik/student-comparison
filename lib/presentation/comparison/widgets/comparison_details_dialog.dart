import '../../../matching/display_fields.dart';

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
      color: color.withValues(alpha: .07),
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
              Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: color)),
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

  const ComparisonDetailsDialog({super.key, required this.row, required this.side});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPsp = side == 'PSP';
    final source = isPsp ? row.psp?.raw : row.udise?.raw;
    final fields = visibleFields(source ?? const {}).entries.toList();
    final name = isPsp ? row.psp?.studentName : row.udise?.studentName;
    final extra = <String>{};
    if (row.psp != null && row.udise != null) {
      for (final field in sharedFields(row.psp!,row.udise!)) {
        if (field.mismatch) extra.add(isPsp ? field.pspKey : field.udiseKey);
      }
    }
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12,vertical: 22),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 640, height: MediaQuery.sizeOf(context).height * .87,
        child: Column(children: [
          ColoredBox(
            color: scheme.primaryContainer,
            child: ListTile(
              title: Text(name ?? 'Student', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('$side  ·  ${_statusLabel(row.type)}  ·  ${row.score}%'),
              trailing: IconButton(tooltip:'Close',icon:const Icon(Icons.close),onPressed:()=>Navigator.pop(context)),
            ),
          ),
          Expanded(child: SelectionArea(child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16,8,16,18),
            itemCount: fields.length,
            separatorBuilder: (_, index)=>const Divider(height:1),
            itemBuilder: (_, i) {
              final field=fields[i];
              final mismatch=extra.contains(field.key) || _isMismatchField(field.key);
              return Padding(
                padding:const EdgeInsets.symmetric(vertical:11),
                child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Expanded(flex:4,child:Text(displayLabel(field.key),
                    style:TextStyle(color:scheme.onSurfaceVariant,fontSize:13))),
                  const SizedBox(width:12),
                  Expanded(flex:6,child:Text(field.value,
                    style:TextStyle(fontWeight:FontWeight.w600,color:mismatch?scheme.error:scheme.onSurface))),
                  if(mismatch) Icon(Icons.warning_amber_rounded,size:17,color:scheme.error),
                ]),
              );
            },
          ))),
        ]),
      ),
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
