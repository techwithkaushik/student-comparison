import 'package:flutter/material.dart';
import '../../../matching/models.dart';
import '../../../matching/shared_fields.dart';
import '../../../matching/normalizers.dart';
import 'field_text.dart';

Future<Set<String>?> showFieldReview(BuildContext context,ComparisonRow row) {
  final colors = ComparisonColors(context);
  final p = row.psp;
  final fee = row.fee;
  final u = row.udise!;
  final hidden = {...row.ignored};
  final fields = <String,List<String>>{
    if (p != null) ...{
      'NAME_MISMATCH':['Name',p.studentName,u.studentName],
      'FATHER_MISMATCH':['Father',p.fatherName,u.fatherName],
      'MOTHER_MISMATCH':['Mother',p.motherName,u.motherName],
      'GENDER_MISMATCH':['Gender',p.genderNormValue,u.genderNormValue],
      'DOB_MISMATCH':['DOB',p.dobNorm,u.dobNorm],
      'CLASS_MISMATCH':['Class',p.classCanonValue,u.classIdCanon],
      'CATEGORY_MISMATCH':['Category',p.categoryNorm,u.categoryNorm],
      'RELIGION_MISMATCH':['Religion',p.religionNormValue,udiseReligion(row)],
      'MOBILE_MISMATCH':['Mobile',p.mobile,u.mobile],
      'AADHAAR_MISMATCH':['Aadhaar',maskedAadhaar(p.aadhaarLast4),maskedAadhaar(u.uuidLast4)],
      for (final f in sharedFields(p,u)) f.reason:[f.label,f.psp,f.udise],
      for (final f in headerChecks(row))
        f.reason:[f.key=='isRteAvailable' ? 'Getting Free Education / RTE' : f.label,f.psp,f.udise],
    },
    if (fee != null)
      fee.reason:['RTE fee · Class ${fee.grade}',fee.schoolText,fee.udiseText],
  };
  final issues = row.issues.toList();
  return showDialog<Set<String>>(context:context,builder:(ctx)=>StatefulBuilder(
    builder:(context,refresh)=>AlertDialog(
      insetPadding:const EdgeInsets.symmetric(horizontal:12,vertical:22),
      contentPadding:const EdgeInsets.fromLTRB(16,8,12,0),
      title:Text(p?.studentName ?? u.studentName,style:const TextStyle(fontSize:16,fontWeight:FontWeight.bold)),
      content:SizedBox(width:460,child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Row(children:[Expanded(child:Text('Field differences')),Text('Ignore')]),
        const Divider(),
        Flexible(child:ListView.builder(shrinkWrap:true,itemCount:issues.length,itemBuilder:(_,i){
          final reason=issues[i];
          final item=fields[reason] ?? [reason,'',''];
          return Container(
            decoration: colors.line(!hidden.contains(reason)),
            padding: const EdgeInsets.only(left: 7),
            child: Row(children:[
            Expanded(child:Padding(padding:const EdgeInsets.symmetric(vertical:6),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item.first,style:const TextStyle(fontSize:13,fontWeight:FontWeight.bold)),
                for (final j in [1,2])
                  Text("${j == 2 ? 'UDISE+' : reason == fee?.reason ? 'School' : 'PSP'}  ·  ${item[j].isEmpty?'Missing':item[j]}",
                    style:TextStyle(fontSize:12,color:hidden.contains(reason) ? colors.label : colors.error)),
              ]))),
            Switch(value:hidden.contains(reason),onChanged:(v)=>refresh((){
              if (v) { hidden.add(reason); } else { hidden.remove(reason); }
            })),
          ]));
        })),
      ])),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,hidden),child:const Text('Apply')),
      ],
    ),
  ));
}
