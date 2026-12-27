import 'dart:convert';
import 'matching_engine.dart';
import 'models.dart';
import 'shared_fields.dart';

String reviewKey(ComparisonRow row) => jsonEncode([row.psp?.nicId,row.udise?.studentId]);

ComparisonRow reviewedRow(ComparisonRow row, Set<String> ignored) {
  if (row.psp == null || row.udise == null) return row;
  final all = {...row.diffs, ...row.ignored};
  for (final check in headerChecks(row)) {
    if (check.problem) all.add(check.reason);
  }
  final hidden = ignored.intersection(all);
  final active = all.difference(hidden).toList();
  return ComparisonRow(
    psp: row.psp, udise: row.udise, matchTier: row.matchTier, score: row.score,
    type: row.type == MatchType.possibleMatch ? row.type :
        (hasCoreIdentityMismatch(active) ? MatchType.mismatch : MatchType.matched),
    diffs: active, ignored: hidden,
  );
}
