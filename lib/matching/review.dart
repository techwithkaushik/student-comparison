import 'dart:convert';
import 'matching_engine.dart';
import 'models.dart';
import 'rte_fee.dart';
import 'shared_fields.dart';

String reviewKey(ComparisonRow row) => jsonEncode([row.psp?.nicId,row.udise?.studentId]);

ComparisonRow reviewedRow(ComparisonRow row, Set<String> ignored,
    {Map<String,int>? fees}) {
  final student = row.udise;
  if (student == null) return row;
  final fee = fees == null ? row.fee : RteFee.fromStudent(student.raw, fees);
  final all = {...row.diffs, ...row.ignored}
    ..remove(RteFee.mismatch)
    ..remove(RteFee.missing);
  if (fee != null && fee.problem) all.add(fee.reason);
  if (row.psp != null) {
    for (final check in headerChecks(row)) {
      if (check.problem) all.add(check.reason);
    }
  }
  final hidden = ignored.intersection(all);
  final active = all.difference(hidden).toList();
  return ComparisonRow(
    psp: row.psp, udise: row.udise, matchTier: row.matchTier, score: row.score,
    fee: fee,
    type: row.psp == null || row.type == MatchType.possibleMatch ? row.type :
        (hasCoreIdentityMismatch(active) ? MatchType.mismatch : MatchType.matched),
    diffs: active, ignored: hidden,
  );
}
