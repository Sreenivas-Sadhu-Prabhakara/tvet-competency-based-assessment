/// The assessment record: append-only, in the order it was written.
///
/// A competency assessment record decides whether a person may work in their
/// trade, so this register behaves like the paper one it replaces and not like
/// a database row:
///
/// * **Nothing is edited.** There is no edit path and no delete path anywhere
///   in this library — not even a private one.
/// * **Nothing is back-dated.** Every entry carries the tool's own recording
///   time, and an entry whose recording time precedes the last one already
///   written is refused. A date the user asserts (the day they say the
///   assessment happened) is a separate, separately-labelled field.
/// * **A correction is a new entry** that names the entry it supersedes and why
///   ([Entry.supersedesId], [Entry.supersedeReason]). The original stays in the
///   register and stays readable; screens and the Result Summary mark it as
///   superseded. An entry may be superseded once, so the chain never forks.
/// * **Nothing is totalled and stored.** What a unit's state is, and what is
///   still missing, is worked out by replaying the entries — see
///   `assessment.dart`.
///
/// The competency decision itself is the accredited assessor's, recorded as
/// theirs in a [DecisionRecorded] entry. This file provides no way to derive
/// one from ratings.
library;

import 'checklist.dart';
import 'dates.dart';

/// Refusal by the register. The message is shown to the user as written.
class RegisterException implements Exception {
  const RegisterException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// How one criterion was rated. Deliberately not a score: TESDA competency
/// assessment is a judgement against criteria, not a mark out of ten, and a
/// number here would invite the tool to add them up.
enum Rating {
  observed('Observed / demonstrated'),
  notObserved('Not observed'),
  notApplicable('Not applicable');

  const Rating(this.label);
  final String label;

  static Rating fromName(Object? name) => Rating.values.firstWhere(
    (r) => r.name == name,
    orElse: () => throw FormatException('unknown rating $name'),
  );
}

/// The assessor's recorded judgement. Produced only by a person.
enum Decision {
  competent('COMPETENT'),
  notYetCompetent('NOT YET COMPETENT');

  const Decision(this.label);
  final String label;

  static Decision fromName(Object? name) => Decision.values.firstWhere(
    (d) => d.name == name,
    orElse: () => throw FormatException('unknown decision $name'),
  );
}

enum EvidenceKind {
  photo('Photo'),
  video('Video');

  const EvidenceKind(this.label);
  final String label;

  static EvidenceKind fromName(Object? name) => EvidenceKind.values.firstWhere(
    (k) => k.name == name,
    orElse: () => throw FormatException('unknown evidence kind $name'),
  );
}

/// One line of the register. Immutable; every field is final.
sealed class Entry {
  const Entry({
    required this.id,
    required this.recordedAt,
    required this.recordedBy,
    this.supersedesId = '',
    this.supersedeReason = '',
  });

  final String id;

  /// This tool's clock, when the line was written. Never user-supplied.
  final String recordedAt;

  /// Who was operating the tool when it was written, as typed.
  final String recordedBy;

  /// The entry this one corrects, or empty.
  final String supersedesId;
  final String supersedeReason;

  bool get isCorrection => supersedesId.isNotEmpty;

  /// What the line is about, for the audit list.
  String get kindLabel;

  /// The session it belongs to, or empty for register-wide lines.
  String get sessionId;

  Map<String, Object?> baseJson() => {
    'type': runtimeType.toString(),
    'id': id,
    'recordedAt': recordedAt,
    'recordedBy': recordedBy,
    if (supersedesId.isNotEmpty) 'supersedesId': supersedesId,
    if (supersedeReason.isNotEmpty) 'supersedeReason': supersedeReason,
  };

  Map<String, Object?> toJson();

  static Entry fromJson(Map<String, Object?> j) {
    final type = j['type'];
    return switch (type) {
      'ChecklistLoaded' => ChecklistLoaded._fromJson(j),
      'SessionOpened' => SessionOpened._fromJson(j),
      'RatingRecorded' => RatingRecorded._fromJson(j),
      'EvidenceCaptured' => EvidenceCaptured._fromJson(j),
      'DecisionRecorded' => DecisionRecorded._fromJson(j),
      'SummaryIssued' => SummaryIssued._fromJson(j),
      _ => throw FormatException('unknown register entry type $type'),
    };
  }
}

String _s(Map<String, Object?> j, String k) {
  final v = j[k];
  if (v is String) return v;
  throw FormatException('register entry field $k is not text');
}

String _os(Map<String, Object?> j, String k) {
  final v = j[k];
  return v is String ? v : '';
}

int _i(Map<String, Object?> j, String k) {
  final v = j[k];
  if (v is int) return v;
  throw FormatException('register entry field $k is not a whole number');
}

/// A CBC checklist file was loaded for one qualification.
class ChecklistLoaded extends Entry {
  const ChecklistLoaded({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.qualificationCode,
    required this.qualificationTitle,
    required this.unitCount,
    required this.itemCount,
    required this.sourceLine,
    super.supersedesId,
    super.supersedeReason,
  });

  final String qualificationCode;
  final String qualificationTitle;
  final int unitCount;
  final int itemCount;

  /// The source stamp as one line, kept on the entry so the audit trail still
  /// reads correctly after a later edition replaces the checklist.
  final String sourceLine;

  @override
  String get kindLabel => 'Checklist loaded';

  @override
  String get sessionId => '';

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'qualificationCode': qualificationCode,
    'qualificationTitle': qualificationTitle,
    'unitCount': unitCount,
    'itemCount': itemCount,
    'sourceLine': sourceLine,
  };

  static ChecklistLoaded _fromJson(Map<String, Object?> j) => ChecklistLoaded(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    qualificationCode: _s(j, 'qualificationCode'),
    qualificationTitle: _s(j, 'qualificationTitle'),
    unitCount: _i(j, 'unitCount'),
    itemCount: _i(j, 'itemCount'),
    sourceLine: _os(j, 'sourceLine'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// A candidate sat down to be assessed.
class SessionOpened extends Entry {
  const SessionOpened({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.candidateName,
    required this.candidateReference,
    required this.qualificationCode,
    required this.assessmentDate,
    this.venue = '',
    this.assessorName = '',
    this.assessorAccreditation = '',
    super.supersedesId,
    super.supersedeReason,
  });

  final String candidateName;

  /// The centre's own reference for the candidate's application, as typed.
  final String candidateReference;

  final String qualificationCode;

  /// The day the user says the assessment was carried out (`YYYY-MM-DD`).
  /// Asserted, not proven — compare with [recordedAt].
  final String assessmentDate;

  final String venue;
  final String assessorName;
  final String assessorAccreditation;

  /// The session this entry opens (its own id for an original; the superseded
  /// entry's id when it is a correction, so both describe the same session).
  @override
  String get sessionId => supersedesId.isEmpty ? id : supersedesId;

  @override
  String get kindLabel =>
      isCorrection ? 'Session details corrected' : 'Session opened';

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'candidateName': candidateName,
    'candidateReference': candidateReference,
    'qualificationCode': qualificationCode,
    'assessmentDate': assessmentDate,
    'venue': venue,
    'assessorName': assessorName,
    'assessorAccreditation': assessorAccreditation,
  };

  static SessionOpened _fromJson(Map<String, Object?> j) => SessionOpened(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    candidateName: _s(j, 'candidateName'),
    candidateReference: _os(j, 'candidateReference'),
    qualificationCode: _s(j, 'qualificationCode'),
    assessmentDate: _s(j, 'assessmentDate'),
    venue: _os(j, 'venue'),
    assessorName: _os(j, 'assessorName'),
    assessorAccreditation: _os(j, 'assessorAccreditation'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// One criterion of one unit, rated.
class RatingRecorded extends Entry {
  const RatingRecorded({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.sessionId,
    required this.unitCode,
    required this.itemCode,
    required this.rating,
    this.note = '',
    super.supersedesId,
    super.supersedeReason,
  });

  @override
  final String sessionId;
  final String unitCode;
  final String itemCode;
  final Rating rating;
  final String note;

  @override
  String get kindLabel => isCorrection ? 'Rating corrected' : 'Rating recorded';

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'sessionId': sessionId,
    'unitCode': unitCode,
    'itemCode': itemCode,
    'rating': rating.name,
    'note': note,
  };

  static RatingRecorded _fromJson(Map<String, Object?> j) => RatingRecorded(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    sessionId: _s(j, 'sessionId'),
    unitCode: _s(j, 'unitCode'),
    itemCode: _s(j, 'itemCode'),
    rating: Rating.fromName(j['rating']),
    note: _os(j, 'note'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// A photo or video kept in the centre's local evidence store.
///
/// [fileName] carries no candidate name, reference or date — see
/// `evidenceFileName`. The file itself never leaves the tablet.
class EvidenceCaptured extends Entry {
  const EvidenceCaptured({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.sessionId,
    required this.unitCode,
    required this.kind,
    required this.fileName,
    this.itemCode = '',
    this.caption = '',
    super.supersedesId,
    super.supersedeReason,
  });

  @override
  final String sessionId;
  final String unitCode;

  /// Empty when the evidence covers the whole unit rather than one criterion.
  final String itemCode;
  final EvidenceKind kind;
  final String fileName;
  final String caption;

  @override
  String get kindLabel =>
      isCorrection ? 'Evidence replaced' : '${kind.label} evidence captured';

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'sessionId': sessionId,
    'unitCode': unitCode,
    'itemCode': itemCode,
    'kind': kind.name,
    'fileName': fileName,
    'caption': caption,
  };

  static EvidenceCaptured _fromJson(Map<String, Object?> j) => EvidenceCaptured(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    sessionId: _s(j, 'sessionId'),
    unitCode: _s(j, 'unitCode'),
    itemCode: _os(j, 'itemCode'),
    kind: EvidenceKind.fromName(j['kind']),
    fileName: _s(j, 'fileName'),
    caption: _os(j, 'caption'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// The assessor's competency decision, for one unit or for the qualification.
///
/// The tool never creates one of these by itself and has no function that
/// turns ratings into a decision. [assessorName] is required and is recorded on
/// the entry, because the judgement is that person's.
class DecisionRecorded extends Entry {
  const DecisionRecorded({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.sessionId,
    required this.decision,
    required this.assessorName,
    this.unitCode = '',
    this.assessorAccreditation = '',
    this.basis = '',
    super.supersedesId,
    super.supersedeReason,
  });

  @override
  final String sessionId;

  /// Empty for the decision on the qualification as a whole.
  final String unitCode;
  final Decision decision;
  final String assessorName;

  /// The assessor's accreditation number as they stated it. Not verified by
  /// this tool, and never invented by it.
  final String assessorAccreditation;

  /// What the assessor says the judgement rests on, in their words.
  final String basis;

  bool get isOverall => unitCode.isEmpty;

  @override
  String get kindLabel => isOverall
      ? 'Assessor recorded the overall result'
      : "Assessor's decision on $unitCode";

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'sessionId': sessionId,
    'unitCode': unitCode,
    'decision': decision.name,
    'assessorName': assessorName,
    'assessorAccreditation': assessorAccreditation,
    'basis': basis,
  };

  static DecisionRecorded _fromJson(Map<String, Object?> j) => DecisionRecorded(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    sessionId: _s(j, 'sessionId'),
    unitCode: _os(j, 'unitCode'),
    decision: Decision.fromName(j['decision']),
    assessorName: _s(j, 'assessorName'),
    assessorAccreditation: _os(j, 'assessorAccreditation'),
    basis: _os(j, 'basis'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// A Result Summary was produced and handed on. Recorded so a centre can tell
/// which copy went out, and when.
class SummaryIssued extends Entry {
  const SummaryIssued({
    required super.id,
    required super.recordedAt,
    required super.recordedBy,
    required this.sessionId,
    required this.copyNumber,
    this.handedTo = '',
    super.supersedesId,
    super.supersedeReason,
  });

  @override
  final String sessionId;
  final int copyNumber;
  final String handedTo;

  @override
  String get kindLabel => 'Result Summary copy $copyNumber issued';

  @override
  Map<String, Object?> toJson() => {
    ...baseJson(),
    'sessionId': sessionId,
    'copyNumber': copyNumber,
    'handedTo': handedTo,
  };

  static SummaryIssued _fromJson(Map<String, Object?> j) => SummaryIssued(
    id: _s(j, 'id'),
    recordedAt: _s(j, 'recordedAt'),
    recordedBy: _s(j, 'recordedBy'),
    sessionId: _s(j, 'sessionId'),
    copyNumber: _i(j, 'copyNumber'),
    handedTo: _os(j, 'handedTo'),
    supersedesId: _os(j, 'supersedesId'),
    supersedeReason: _os(j, 'supersedeReason'),
  );
}

/// Centre-wide settings. Every figure here is the centre's own, never a TESDA
/// rule this tool claims to know.
class Settings {
  const Settings({
    this.centreName = '',
    this.centreAccreditation = '',
    this.assessorName = '',
    this.assessorAccreditation = '',
    this.minEvidencePerUnit = 1,
  });

  final String centreName;

  /// As printed on the centre's own accreditation papers. Not verified here.
  final String centreAccreditation;

  final String assessorName;
  final String assessorAccreditation;

  /// How many captured photos or videos this centre wants per unit before it
  /// calls the unit's evidence complete. **A centre policy, not a TESDA
  /// requirement** — the tool has no view on how much evidence is enough.
  final int minEvidencePerUnit;

  Settings copyWith({
    String? centreName,
    String? centreAccreditation,
    String? assessorName,
    String? assessorAccreditation,
    int? minEvidencePerUnit,
  }) => Settings(
    centreName: centreName ?? this.centreName,
    centreAccreditation: centreAccreditation ?? this.centreAccreditation,
    assessorName: assessorName ?? this.assessorName,
    assessorAccreditation: assessorAccreditation ?? this.assessorAccreditation,
    minEvidencePerUnit: minEvidencePerUnit ?? this.minEvidencePerUnit,
  );

  Map<String, Object?> toJson() => {
    'centreName': centreName,
    'centreAccreditation': centreAccreditation,
    'assessorName': assessorName,
    'assessorAccreditation': assessorAccreditation,
    'minEvidencePerUnit': minEvidencePerUnit,
  };

  factory Settings.fromJson(Map<String, Object?> j) => Settings(
    centreName: _os(j, 'centreName'),
    centreAccreditation: _os(j, 'centreAccreditation'),
    assessorName: _os(j, 'assessorName'),
    assessorAccreditation: _os(j, 'assessorAccreditation'),
    minEvidencePerUnit:
        (j['minEvidencePerUnit'] is int ? j['minEvidencePerUnit'] as int : 1)
            .clamp(0, 20),
  );
}

/// The whole record: the loaded checklists, the settings, and every line ever
/// written, in write order.
class Register {
  const Register({
    this.library = ChecklistLibrary.empty,
    this.entries = const <Entry>[],
    this.settings = const Settings(),
  });

  static const Register empty = Register();

  final ChecklistLibrary library;
  final List<Entry> entries;
  final Settings settings;

  Register withSettings(Settings s) =>
      Register(library: library, entries: entries, settings: s);

  /// Appends [entry]. The only way anything enters the register.
  ///
  /// Throws [RegisterException] when the line would break the register's
  /// promises: a repeated id, a blank operator, a recording time this tool did
  /// not write, a recording time before the last line, or a correction that
  /// does not name a correctable entry.
  Register add(Entry entry, {ChecklistLibrary? library}) {
    if (entry.recordedBy.trim().isEmpty) {
      throw const RegisterException(
        'Say who is at the tablet before writing to the record.',
      );
    }
    if (!isIsoTimestamp(entry.recordedAt)) {
      throw const RegisterException(
        'The recording time is not one this app wrote.',
      );
    }
    if (entryById(entry.id) != null) {
      throw RegisterException('Entry ${entry.id} is already in the record.');
    }
    if (entries.isNotEmpty) {
      final last = entries.last.recordedAt;
      if (entry.recordedAt.compareTo(last) < 0) {
        throw RegisterException(
          'This record cannot be back-dated: the last line was written at '
          '$last and this one claims ${entry.recordedAt}. If the tablet clock '
          'is wrong, fix the clock first.',
        );
      }
    }
    if (entry.isCorrection) {
      final original = entryById(entry.supersedesId);
      if (original == null) {
        throw RegisterException(
          'There is no entry ${entry.supersedesId} to correct.',
        );
      }
      if (original.runtimeType != entry.runtimeType) {
        throw const RegisterException(
          'A correction has to be the same kind of line as the entry it '
          'replaces.',
        );
      }
      if (entry.supersedeReason.trim().isEmpty) {
        throw const RegisterException('Say why this entry is being corrected.');
      }
      if (isSuperseded(original.id)) {
        throw RegisterException(
          'Entry ${original.id} has already been corrected. Correct the '
          'correction instead, so the chain stays readable.',
        );
      }
    }
    // A second line about the same thing, not marked as a correction, would be
    // an edit with no trail. Make the operator declare it.
    final clash = _standingClash(entry);
    if (clash != null && clash.id != entry.supersedesId) {
      throw RegisterException(
        '${clash.kindLabel} is already in the record (${clash.id}). Correct '
        'that entry instead of writing a second one.',
      );
    }
    return Register(
      library: library ?? this.library,
      entries: [...entries, entry],
      settings: settings,
    );
  }

  Entry? entryById(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// The standing entry [entry] would duplicate, if there is one. Ratings are
  /// one per criterion and decisions one per unit; evidence and issued copies
  /// may repeat, so they never clash.
  Entry? _standingClash(Entry entry) {
    switch (entry) {
      case RatingRecorded r:
        for (final e in standingOfType<RatingRecorded>()) {
          if (e.sessionId == r.sessionId &&
              e.unitCode == r.unitCode &&
              e.itemCode == r.itemCode) {
            return e;
          }
        }
      case DecisionRecorded d:
        for (final e in standingOfType<DecisionRecorded>()) {
          if (e.sessionId == d.sessionId && e.unitCode == d.unitCode) return e;
        }
      // A candidate may be assessed again, so a second session is not a clash;
      // evidence and issued copies are meant to repeat.
      case ChecklistLoaded _:
      case EvidenceCaptured _:
      case SummaryIssued _:
      case SessionOpened _:
        return null;
    }
    return null;
  }

  /// Ids that a later correction has replaced.
  Set<String> get supersededIds => {
    for (final e in entries)
      if (e.supersedesId.isNotEmpty) e.supersedesId,
  };

  bool isSuperseded(String id) => supersededIds.contains(id);

  /// The lines that currently stand: everything not replaced by a correction.
  /// Superseded lines are still in [entries] and still shown in the audit
  /// trail — they are never removed.
  List<Entry> get standing => [
    for (final e in entries)
      if (!isSuperseded(e.id)) e,
  ];

  List<T> standingOfType<T extends Entry>() => standing.whereType<T>().toList();

  /// The chain from the first version of an entry to the one that stands now,
  /// oldest first. A single uncorrected entry gives a chain of one.
  List<Entry> chainFor(String id) {
    var head = entryById(id);
    if (head == null) return const [];
    // Walk back to the original.
    while (head!.supersedesId.isNotEmpty) {
      final prev = entryById(head.supersedesId);
      if (prev == null) break;
      head = prev;
    }
    final chain = <Entry>[head];
    while (true) {
      Entry? next;
      for (final e in entries) {
        if (e.supersedesId == chain.last.id) {
          next = e;
          break;
        }
      }
      if (next == null) return chain;
      chain.add(next);
    }
  }

  /// The standing session rows, in the order they were opened.
  List<SessionOpened> get sessions {
    final out = <SessionOpened>[];
    for (final e in entries) {
      if (e is! SessionOpened) continue;
      final standingVersion = chainFor(e.id).last;
      if (standingVersion is SessionOpened &&
          standingVersion.sessionId == e.sessionId &&
          !out.any((s) => s.sessionId == e.sessionId)) {
        out.add(standingVersion);
      }
    }
    return out;
  }

  SessionOpened? sessionById(String sessionId) {
    for (final s in sessions) {
      if (s.sessionId == sessionId) return s;
    }
    return null;
  }

  List<Entry> entriesForSession(String sessionId) => [
    for (final e in entries)
      if (e.sessionId == sessionId) e,
  ];

  /// How many Result Summary copies have been issued for a session.
  int summaryCopies(String sessionId) => standingOfType<SummaryIssued>()
      .where((s) => s.sessionId == sessionId)
      .length;

  Map<String, Object?> toJson() => {
    'formatVersion': 1,
    'library': library.toJson(),
    'settings': settings.toJson(),
    'entries': [for (final e in entries) e.toJson()],
  };

  factory Register.fromJson(Object? decoded) {
    if (decoded is! Map) {
      throw const FormatException('the stored record is not an object');
    }
    final j = decoded.map((k, v) => MapEntry('$k', v));
    final rawEntries = j['entries'];
    if (rawEntries is! List) {
      throw const FormatException('the stored record has no entry list');
    }
    return Register(
      library: j['library'] == null
          ? ChecklistLibrary.empty
          : ChecklistLibrary.fromJson(
              (j['library'] as Map).map((k, v) => MapEntry('$k', v)),
            ),
      settings: j['settings'] == null
          ? const Settings()
          : Settings.fromJson(
              (j['settings'] as Map).map((k, v) => MapEntry('$k', v)),
            ),
      entries: [
        for (final e in rawEntries)
          Entry.fromJson((e as Map).map((k, v) => MapEntry('$k', v))),
      ],
    );
  }
}

/// A name for an evidence file that says nothing about the candidate.
///
/// Photos and videos of candidates are personal data. The file name is built
/// only from the entry id — which is a clock reading and a counter — so a
/// directory listing, a backup index or a share dialog never leaks who is in
/// the picture, what they were assessed in, or when.
String evidenceFileName(String entryId, String extension) {
  final safeId = entryId.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '');
  final ext = extension.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
  return 'ev-$safeId.${ext.isEmpty ? 'bin' : ext}';
}
