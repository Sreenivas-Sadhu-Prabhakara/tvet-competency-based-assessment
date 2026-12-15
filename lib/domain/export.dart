/// CSV of the register, for the centre's own backup.
///
/// There is no cloud copy of this record, so the CSV is the backup. It holds
/// candidate names and so is personal data: see the README for who may read it.
/// The file **name** carries no candidate identifier, only a date.
///
/// Superseded lines are exported too, with the id that replaced them, because
/// an audit trail with the corrections quietly dropped is not an audit trail.
library;

import 'register.dart';

String csvCell(String v) {
  final needsQuotes = v.contains(',') || v.contains('"') || v.contains('\n');
  final escaped = v.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

String csvRow(List<String> cells) => cells.map(csvCell).join(',');

const List<String> registerCsvHeader = [
  'recorded_at_utc',
  'recorded_by',
  'entry_id',
  'entry_kind',
  'session_id',
  'candidate',
  'qualification',
  'unit_code',
  'item_code',
  'detail',
  'superseded_by',
  'supersedes_id',
  'supersede_reason',
];

/// Every line ever written, in write order.
String registerCsv(Register register) {
  final replacedBy = <String, String>{
    for (final e in register.entries)
      if (e.supersedesId.isNotEmpty) e.supersedesId: e.id,
  };

  final b = StringBuffer()..writeln(csvRow(registerCsvHeader));
  for (final e in register.entries) {
    final session = e.sessionId.isEmpty
        ? null
        : register.sessionById(e.sessionId);
    b.writeln(
      csvRow([
        e.recordedAt,
        e.recordedBy,
        e.id,
        e.kindLabel,
        e.sessionId,
        session?.candidateName ?? '',
        session?.qualificationCode ?? '',
        _unitCode(e),
        _itemCode(e),
        _detail(e),
        replacedBy[e.id] ?? '',
        e.supersedesId,
        e.supersedeReason,
      ]),
    );
  }
  return b.toString();
}

String _unitCode(Entry e) => switch (e) {
  RatingRecorded r => r.unitCode,
  EvidenceCaptured v => v.unitCode,
  DecisionRecorded d => d.unitCode,
  _ => '',
};

String _itemCode(Entry e) => switch (e) {
  RatingRecorded r => r.itemCode,
  EvidenceCaptured v => v.itemCode,
  _ => '',
};

String _detail(Entry e) => switch (e) {
  ChecklistLoaded c =>
    '${c.qualificationCode}: ${c.unitCount} units, ${c.itemCount} criteria '
        '— ${c.sourceLine}',
  SessionOpened s =>
    'assessment date entered ${s.assessmentDate}'
        '${s.venue.isEmpty ? '' : ', venue ${s.venue}'}'
        '${s.assessorName.isEmpty ? '' : ', assessor ${s.assessorName}'}',
  RatingRecorded r =>
    '${r.rating.label}${r.note.isEmpty ? '' : ' — ${r.note}'}',
  EvidenceCaptured v =>
    '${v.kind.label} ${v.fileName}${v.caption.isEmpty ? '' : ' — ${v.caption}'}',
  DecisionRecorded d =>
    '${d.decision.label} recorded by ${d.assessorName}'
        '${d.assessorAccreditation.isEmpty ? '' : ' (${d.assessorAccreditation})'}'
        '${d.basis.isEmpty ? '' : ' — ${d.basis}'}',
  SummaryIssued s =>
    'copy ${s.copyNumber}${s.handedTo.isEmpty ? '' : ' handed to ${s.handedTo}'}',
};

/// `assessment-register-2026-12-15.csv` — no candidate, no qualification, no
/// session id in the name.
String registerCsvFileName(String today) => 'assessment-register-$today.csv';

/// `result-summary-<session>-copy<n>.txt`. The session id is a clock reading
/// and a counter, not a candidate identifier.
String summaryFileName(String sessionId, int copyNumber) {
  final safe = sessionId.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '');
  return 'result-summary-$safe-copy$copyNumber.txt';
}
