/// What has been recorded, and what is still missing — worked out by replaying
/// the register. Nothing here is stored and nothing here is a verdict.
///
/// **This file cannot produce a competency decision and must never be made
/// able to.** The accredited assessor judges; the tool records. What it does
/// instead is tell the assessor what is still missing before they judge: units
/// with no checklist loaded, criteria with no rating, units short of the
/// evidence the centre asked for. The strongest thing it will say about a unit
/// is "ready for the assessor's decision", which is a statement about the
/// paperwork, not about the candidate.
///
/// Every gap reads as a gap. A unit with no checklist loaded reads as *no
/// checklist loaded*; a unit short of evidence reads as *evidence incomplete*.
/// Neither is ever shown as a clean pass, and a session with nothing recorded
/// in it is never shown as finished.
library;

import 'checklist.dart';
import 'register.dart';

/// The headline state of one unit of competency. None of these values means
/// the candidate is competent; the assessor's own decision is carried
/// separately in [UnitProgress.decision].
enum UnitState {
  /// This tool holds no checklist for the unit, so there is nothing to assess
  /// against. Not a pass, not a fail — an absence.
  noChecklistLoaded('No checklist loaded'),

  /// A checklist is loaded and not one criterion has been rated yet.
  nothingRecorded('Nothing recorded yet'),

  /// Some criteria are still unrated.
  ratingsIncomplete('Ratings incomplete'),

  /// Every criterion is rated, but evidence the file or the centre asked for
  /// is not in the evidence store.
  evidenceIncomplete('Evidence incomplete'),

  /// Everything the centre asked for is recorded. The decision is still the
  /// assessor's to make and has not been made by this tool.
  readyForDecision('Ready for the assessor’s decision');

  const UnitState(this.label);
  final String label;

  /// True where the unit is not finished being recorded. Used to mark a
  /// decision that was taken over an incomplete record.
  bool get hasGap => this != readyForDecision;
}

/// One unit, replayed.
class UnitProgress {
  const UnitProgress({
    required this.unitCode,
    required this.unitTitle,
    required this.state,
    required this.itemsTotal,
    required this.ratings,
    required this.unratedItemCodes,
    required this.itemsAwaitingEvidence,
    required this.evidenceCount,
    required this.minEvidencePerUnit,
    this.decision,
  });

  final String unitCode;

  /// Empty when the unit is not in the loaded checklist.
  final String unitTitle;

  final UnitState state;
  final int itemsTotal;

  /// The standing rating for each criterion, by criterion code.
  final Map<String, RatingRecorded> ratings;

  /// Criteria in the loaded checklist with no standing rating.
  final List<String> unratedItemCodes;

  /// Criteria whose source document marks evidence as required and which have
  /// no evidence entry against them.
  final List<String> itemsAwaitingEvidence;

  final int evidenceCount;

  /// The centre's own figure, repeated here so the screen can explain the
  /// shortfall without reaching for settings.
  final int minEvidencePerUnit;

  /// The assessor's recorded decision for this unit, or null if they have not
  /// recorded one. Never filled in by the tool.
  final DecisionRecorded? decision;

  int get itemsRated => ratings.length;

  bool get hasChecklist => state != UnitState.noChecklistLoaded;

  bool get evidenceShortOfPolicy => evidenceCount < minEvidencePerUnit;

  /// True when the assessor recorded a decision while the record still had
  /// gaps. Shown beside the decision, never used to change it.
  bool get decisionOverGaps => decision != null && state.hasGap;

  /// Criteria rated `notObserved`. Listed for the assessor, never counted into
  /// an outcome.
  List<String> get notObservedItemCodes => [
    for (final e in ratings.entries)
      if (e.value.rating == Rating.notObserved) e.key,
  ];

  /// One line for the screen and the summary. It states what was recorded and
  /// what is missing; where the assessor has recorded a decision, that is
  /// attributed to them by name.
  String get headline {
    final d = decision;
    if (d == null) return state.label;
    return '${d.decision.label} — recorded by ${d.assessorName}'
        '${decisionOverGaps ? ' (over an incomplete record)' : ''}';
  }
}

/// A whole session, replayed.
class SessionProgress {
  const SessionProgress({
    required this.session,
    required this.qualification,
    required this.units,
    required this.evidence,
    required this.warnings,
    this.overallDecision,
  });

  final SessionOpened session;

  /// Null when no checklist is loaded for the session's qualification code.
  final Qualification? qualification;

  final List<UnitProgress> units;

  /// Every standing evidence entry in the session, newest last.
  final List<EvidenceCaptured> evidence;

  /// Things a reader must not miss: a missing checklist, ratings against
  /// criteria that are no longer in the loaded edition, a decision recorded
  /// over gaps. Shown at the top of the session screen and on the summary.
  final List<String> warnings;

  /// The assessor's recorded result for the qualification as a whole, or null.
  final DecisionRecorded? overallDecision;

  bool get checklistLoaded => qualification != null;

  bool get anyGap => !checklistLoaded || units.any((u) => u.state.hasGap);

  int get unitsWithDecision => units.where((u) => u.decision != null).length;

  List<UnitProgress> get unitsWithoutDecision => [
    for (final u in units)
      if (u.decision == null) u,
  ];

  /// What the session screen shows as its one-line state. It describes the
  /// record, not the candidate, unless the assessor has recorded a result.
  String get headline {
    if (!checklistLoaded) {
      return 'No checklist loaded for ${session.qualificationCode}';
    }
    final o = overallDecision;
    if (o != null) {
      return '${o.decision.label} — recorded by ${o.assessorName}';
    }
    if (units.isEmpty) return 'No units in the loaded checklist';
    if (unitsWithDecision == 0) {
      return anyGap
          ? 'Recording in progress — no decision recorded'
          : 'Ready for the assessor’s decisions';
    }
    return '$unitsWithDecision of ${units.length} units decided — '
        'no overall result recorded';
  }
}

/// Replays the register for one session.
///
/// [sessionId] that is not in the register returns null, and callers say so
/// out loud rather than showing an empty, healthy-looking screen.
SessionProgress? assessSession(Register register, String sessionId) {
  final session = register.sessionById(sessionId);
  if (session == null) return null;

  final qualification = register.library.byCode(session.qualificationCode);
  final sessionEntries = register.standing
      .where((e) => e.sessionId == sessionId)
      .toList();

  final ratings = sessionEntries.whereType<RatingRecorded>().toList();
  final evidence = sessionEntries.whereType<EvidenceCaptured>().toList();
  final decisions = sessionEntries.whereType<DecisionRecorded>().toList();

  DecisionRecorded? overall;
  final unitDecisions = <String, DecisionRecorded>{};
  for (final d in decisions) {
    if (d.isOverall) {
      overall = d;
    } else {
      unitDecisions[d.unitCode] = d;
    }
  }

  final warnings = <String>[];
  if (qualification == null) {
    warnings.add(
      'No CBC checklist is loaded for qualification '
      '"${session.qualificationCode}". This tool has no data for it: nothing '
      'in this session has been checked against any checklist. Load the '
      'centre’s checklist file before assessing.',
    );
  }

  final units = <UnitProgress>[];
  final knownUnitCodes = <String>{};

  for (final unit in qualification?.units ?? const <CompetencyUnit>[]) {
    knownUnitCodes.add(unit.code);
    units.add(
      _unitProgress(
        unit: unit,
        ratings: ratings.where((r) => r.unitCode == unit.code).toList(),
        evidence: evidence.where((e) => e.unitCode == unit.code).toList(),
        decision: unitDecisions[unit.code],
        minEvidencePerUnit: register.settings.minEvidencePerUnit,
      ),
    );
  }

  // Lines recorded against something the loaded checklist does not contain:
  // usually a newer edition was loaded over an older one mid-assessment.
  final orphanUnits = <String>{
    for (final r in ratings)
      if (!knownUnitCodes.contains(r.unitCode)) r.unitCode,
    for (final e in evidence)
      if (!knownUnitCodes.contains(e.unitCode)) e.unitCode,
    for (final d in unitDecisions.values)
      if (!knownUnitCodes.contains(d.unitCode)) d.unitCode,
  };
  if (qualification != null && orphanUnits.isNotEmpty) {
    warnings.add(
      'Lines were recorded against ${orphanUnits.length} unit(s) that the '
      'loaded checklist does not contain (${(orphanUnits.toList()..sort()).join(', ')}). '
      'They are still in the record and still in the audit trail, but they '
      'cannot be shown against a criterion. Check which edition of the '
      'checklist is loaded.',
    );
    for (final code in orphanUnits.toList()..sort()) {
      units.add(
        _unitProgress(
          unit: null,
          unitCode: code,
          ratings: ratings.where((r) => r.unitCode == code).toList(),
          evidence: evidence.where((e) => e.unitCode == code).toList(),
          decision: unitDecisions[code],
          minEvidencePerUnit: register.settings.minEvidencePerUnit,
        ),
      );
    }
  }

  for (final u in units) {
    if (u.decisionOverGaps) {
      warnings.add(
        'The decision on ${u.unitCode} was recorded while the record was '
        'still incomplete (${u.state.label.toLowerCase()}).',
      );
    }
  }
  if (overall != null && units.any((u) => u.decision == null)) {
    warnings.add(
      'An overall result is recorded, but '
      '${units.where((u) => u.decision == null).length} of ${units.length} '
      'unit(s) have no decision recorded against them.',
    );
  }
  if (session.assessmentDate.isNotEmpty &&
      session.assessmentDate != session.recordedAt.substring(0, 10)) {
    warnings.add(
      'The assessment date entered (${session.assessmentDate}) is not the day '
      'this session was opened in the app (${session.recordedAt.substring(0, 10)}). '
      'Both are kept; the entered date is what somebody typed, not something '
      'this tool can confirm.',
    );
  }

  return SessionProgress(
    session: session,
    qualification: qualification,
    units: units,
    evidence: evidence,
    warnings: warnings,
    overallDecision: overall,
  );
}

UnitProgress _unitProgress({
  required CompetencyUnit? unit,
  required List<RatingRecorded> ratings,
  required List<EvidenceCaptured> evidence,
  required DecisionRecorded? decision,
  required int minEvidencePerUnit,
  String unitCode = '',
}) {
  final code = unit?.code ?? unitCode;
  final byItem = <String, RatingRecorded>{
    for (final r in ratings) r.itemCode: r,
  };

  if (unit == null) {
    return UnitProgress(
      unitCode: code,
      unitTitle: '',
      state: UnitState.noChecklistLoaded,
      itemsTotal: 0,
      ratings: byItem,
      unratedItemCodes: const [],
      itemsAwaitingEvidence: const [],
      evidenceCount: evidence.length,
      minEvidencePerUnit: minEvidencePerUnit,
      decision: decision,
    );
  }

  final unrated = [
    for (final i in unit.items)
      if (!byItem.containsKey(i.code)) i.code,
  ];

  final itemsWithEvidence = {
    for (final e in evidence)
      if (e.itemCode.isNotEmpty) e.itemCode,
  };
  final awaitingEvidence = [
    for (final i in unit.items)
      if (i.evidenceRequired && !itemsWithEvidence.contains(i.code)) i.code,
  ];

  final UnitState state;
  if (byItem.isEmpty) {
    state = UnitState.nothingRecorded;
  } else if (unrated.isNotEmpty) {
    state = UnitState.ratingsIncomplete;
  } else if (awaitingEvidence.isNotEmpty ||
      evidence.length < minEvidencePerUnit) {
    state = UnitState.evidenceIncomplete;
  } else {
    state = UnitState.readyForDecision;
  }

  return UnitProgress(
    unitCode: code,
    unitTitle: unit.title,
    state: state,
    itemsTotal: unit.items.length,
    ratings: byItem,
    unratedItemCodes: unrated,
    itemsAwaitingEvidence: awaitingEvidence,
    evidenceCount: evidence.length,
    minEvidencePerUnit: minEvidencePerUnit,
    decision: decision,
  );
}
