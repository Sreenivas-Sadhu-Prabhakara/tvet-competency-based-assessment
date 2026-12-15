import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/assessment.dart';
import '../domain/checklist.dart';
import '../domain/dates.dart';
import '../domain/export.dart';
import '../domain/register.dart';
import '../domain/result_summary.dart';
import 'device.dart';
import 'register_repository.dart';

/// Holds the record the app is showing and writes every change straight to the
/// tablet. Every rule and every judgement-free calculation lives in
/// `lib/domain`; this class only hands out ids, reads the clock, and decides
/// when to save.
///
/// It has no update and no delete. The only write is [_append].
class RegisterStore extends ChangeNotifier {
  RegisterStore(
    this._repository,
    this.device, {
    Register initial = Register.empty,
    String? loadNote,
    DateTime Function()? clock,
  }) : _register = initial,
       _clock = clock ?? DateTime.now {
    _loadNote = loadNote;
  }

  final RegisterRepository _repository;
  final DeviceCapture device;
  final DateTime Function() _clock;

  Register _register;
  Register get register => _register;

  bool get isPersistent => _repository.isPersistent;
  String get storageLocation => _repository.locationDescription;

  /// Set when the stored record could not be read at start-up. Shown until the
  /// user dismisses it; it is the loudest thing on the home screen.
  String? _loadNote;
  String? get loadNote => _loadNote;
  void dismissLoadNote() {
    _loadNote = null;
    notifyListeners();
  }

  /// Set when the last write could not be stored on this tablet.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  /// This tool's own clock reading, as a recording timestamp.
  String now() => isoTimestamp(_clock());
  String today() => isoDate(_clock());

  String newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  /// Who is at the tablet. Writing to an assessment record anonymously is not
  /// allowed, so this has to be filled in before anything can be recorded.
  String get operator => _register.settings.assessorName.trim();
  bool get canRecord => operator.isNotEmpty;

  static const String noOperator =
      'Put the assessor’s name in Settings first. Nothing is written to '
      'an assessment record without a name against it.';

  /// The one write path. Returns the refusal to show the user, or null.
  Future<String?> _append(Entry entry, {ChecklistLibrary? library}) async {
    final Register next;
    try {
      next = _register.add(entry, library: library);
    } on RegisterException catch (e) {
      return e.message;
    }
    _register = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok
        ? null
        : 'This tablet would not store the last line. It is in the app for now '
              'and will be lost when the app closes — write it down.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
    return null;
  }

  Future<String?> saveSettings(Settings s) async {
    _register = _register.withSettings(s);
    notifyListeners();
    final ok = await _repository.save(_register);
    if (!ok) {
      _saveError = 'This tablet would not store the settings.';
      notifyListeners();
    }
    return null;
  }

  /// Asks the tablet for a checklist file, reads it, and records the load.
  ///
  /// Returns the refusal to show, or null when every qualification in the file
  /// loaded. Nothing is loaded partially: a file with one bad line loads
  /// nothing, because a checklist missing criteria reads on screen as a
  /// candidate who has been fully assessed.
  Future<String?> loadChecklistFromFile() async {
    if (!canRecord) return noOperator;
    final String? text;
    try {
      text = await device.readChecklistFile();
    } on DeviceFailure catch (e) {
      return e.message;
    }
    if (text == null) return null; // backed out
    return loadChecklistFromText(text);
  }

  /// The same load, from text already in hand. Separated so the parse and the
  /// recording can be tested without a file browser.
  Future<String?> loadChecklistFromText(String text) async {
    if (!canRecord) return noOperator;
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (e) {
      return 'That file is not valid JSON, so nothing was loaded: ${e.message}';
    }
    final List<Qualification> parsed;
    try {
      parsed = parseChecklistFile(decoded, loadedBy: operator, loadedAt: now());
    } on ChecklistFormatException catch (e) {
      return 'Nothing was loaded. $e';
    }

    for (final q in parsed) {
      final error = await _append(
        ChecklistLoaded(
          id: newId('chk'),
          recordedAt: now(),
          recordedBy: operator,
          qualificationCode: q.code,
          qualificationTitle: q.title,
          unitCount: q.units.length,
          itemCount: q.itemCount,
          sourceLine: q.source.oneLine,
        ),
        library: _register.library.withQualification(q),
      );
      if (error != null) return error;
    }
    return null;
  }

  /// Opens a session and returns its id, or throws [RegisterException] with the
  /// reason it was refused.
  Future<String> openSession({
    required String candidateName,
    required String candidateReference,
    required String qualificationCode,
    required String assessmentDate,
    String venue = '',
    String assessorName = '',
    String assessorAccreditation = '',
  }) async {
    if (!canRecord) throw const RegisterException(noOperator);
    if (candidateName.trim().isEmpty) {
      throw const RegisterException('The candidate needs a name.');
    }
    if (!isIsoDate(assessmentDate)) {
      throw const RegisterException(
        'The assessment date has to be a real date, as YYYY-MM-DD.',
      );
    }
    if (assessmentDate.compareTo(today()) > 0) {
      throw RegisterException(
        'The assessment date ($assessmentDate) is after today (${today()}). '
        'An assessment cannot be recorded before it has happened.',
      );
    }
    final id = newId('ses');
    final error = await _append(
      SessionOpened(
        id: id,
        recordedAt: now(),
        recordedBy: operator,
        candidateName: candidateName.trim(),
        candidateReference: candidateReference.trim(),
        qualificationCode: qualificationCode.trim(),
        assessmentDate: assessmentDate,
        venue: venue.trim(),
        assessorName: assessorName.trim().isEmpty
            ? operator
            : assessorName.trim(),
        assessorAccreditation: assessorAccreditation.trim().isEmpty
            ? _register.settings.assessorAccreditation
            : assessorAccreditation.trim(),
      ),
    );
    if (error != null) throw RegisterException(error);
    return id;
  }

  Future<String?> recordRating({
    required String sessionId,
    required String unitCode,
    required String itemCode,
    required Rating rating,
    String note = '',
    String correctsId = '',
    String reason = '',
  }) async {
    if (!canRecord) return noOperator;
    return _append(
      RatingRecorded(
        id: newId('rat'),
        recordedAt: now(),
        recordedBy: operator,
        sessionId: sessionId,
        unitCode: unitCode,
        itemCode: itemCode,
        rating: rating,
        note: note.trim(),
        supersedesId: correctsId,
        supersedeReason: reason.trim(),
      ),
    );
  }

  /// Takes a photo or video and records it — in that order. If the tablet will
  /// not store the file, no evidence line is written, because a record that
  /// names evidence nobody can open is worse than one that names none.
  Future<String?> captureEvidence({
    required String sessionId,
    required String unitCode,
    required EvidenceKind kind,
    String itemCode = '',
    String caption = '',
  }) async {
    if (!canRecord) return noOperator;
    final PickedMedia? media;
    try {
      media = await device.captureEvidence(kind);
    } on DeviceFailure catch (e) {
      return e.message;
    }
    if (media == null) return null; // backed out

    final id = newId('ev');
    final fileName = evidenceFileName(id, media.extension);
    final stored = await _repository.storeEvidenceFrom(media.path, fileName);
    if (!stored) {
      return 'The ${kind.label.toLowerCase()} could not be stored on this '
          'tablet, so no evidence line was written. Nothing was recorded.';
    }
    return _append(
      EvidenceCaptured(
        id: id,
        recordedAt: now(),
        recordedBy: operator,
        sessionId: sessionId,
        unitCode: unitCode,
        itemCode: itemCode,
        kind: kind,
        fileName: fileName,
        caption: caption.trim(),
      ),
    );
  }

  /// Records a decision **as the assessor's own**.
  ///
  /// The app never calls this by itself, never fills in [decision], and has no
  /// function anywhere that works a decision out from ratings. A decision
  /// against a unit the loaded checklist does not contain is refused: there
  /// would be nothing to have judged against.
  Future<String?> recordDecision({
    required String sessionId,
    required Decision decision,
    required String assessorName,
    String unitCode = '',
    String assessorAccreditation = '',
    String basis = '',
    String correctsId = '',
    String reason = '',
  }) async {
    if (!canRecord) return noOperator;
    if (assessorName.trim().isEmpty) {
      return 'A competency decision has to carry the name of the assessor who '
          'made it.';
    }
    final session = _register.sessionById(sessionId);
    if (session == null) return 'That session is not in the record.';
    final qualification = _register.library.byCode(session.qualificationCode);
    if (qualification == null) {
      return 'No checklist is loaded for ${session.qualificationCode}, so '
          'there is nothing to have assessed against. Load the centre’s '
          'checklist file first.';
    }
    if (unitCode.isNotEmpty && qualification.unitByCode(unitCode) == null) {
      return 'Unit $unitCode is not in the loaded checklist for '
          '${session.qualificationCode}.';
    }
    return _append(
      DecisionRecorded(
        id: newId('dec'),
        recordedAt: now(),
        recordedBy: operator,
        sessionId: sessionId,
        unitCode: unitCode,
        decision: decision,
        assessorName: assessorName.trim(),
        assessorAccreditation: assessorAccreditation.trim(),
        basis: basis.trim(),
        supersedesId: correctsId,
        supersedeReason: reason.trim(),
      ),
    );
  }

  /// The sheet as it would read right now. Nothing is recorded by asking.
  String previewSummary(String sessionId) {
    final progress = assessSession(_register, sessionId);
    if (progress == null) {
      return 'Session $sessionId is not in this record. Nothing can be '
          'summarised for it.';
    }
    return resultSummary(
      _register,
      progress,
      copyNumber: _register.summaryCopies(sessionId) + 1,
      generatedAt: now(),
    );
  }

  /// Records that a copy was produced, writes it next to the record and hands
  /// it to the tablet's share sheet.
  Future<String?> issueSummary(String sessionId, {String handedTo = ''}) async {
    if (!canRecord) return noOperator;
    final progress = assessSession(_register, sessionId);
    if (progress == null) return 'That session is not in the record.';

    final copyNumber = _register.summaryCopies(sessionId) + 1;
    final at = now();
    final error = await _append(
      SummaryIssued(
        id: newId('sum'),
        recordedAt: at,
        recordedBy: operator,
        sessionId: sessionId,
        copyNumber: copyNumber,
        handedTo: handedTo.trim(),
      ),
    );
    if (error != null) return error;

    final text = resultSummary(
      _register,
      progress,
      copyNumber: copyNumber,
      generatedAt: at,
    );
    final path = await _repository.writeShareFile(
      summaryFileName(sessionId, copyNumber),
      text,
    );
    await device.share(
      subject: 'Competency Assessment Result Summary (working sheet)',
      text: text,
      filePaths: path == null ? const [] : [path],
    );
    return null;
  }

  /// Hands the whole register out as CSV — the centre's only backup.
  Future<String?> exportRegisterCsv() async {
    final name = registerCsvFileName(today());
    final path = await _repository.writeShareFile(name, registerCsv(_register));
    await device.share(
      subject: 'Assessment register backup',
      text: path == null
          ? registerCsv(_register)
          : 'The assessment register as CSV. It names candidates: treat it as '
                'personal data.',
      filePaths: path == null ? const [] : [path],
    );
    return path == null
        ? 'This tablet would not write the file, so the CSV was shared as text '
              'instead.'
        : null;
  }

  /// Evidence the record names but the store no longer holds — a deleted file,
  /// a restore that left the photos behind. Surfaced on the session screen.
  List<String> missingEvidence(String sessionId) => _repository.missingEvidence(
    _register
        .standingOfType<EvidenceCaptured>()
        .where((e) => e.sessionId == sessionId)
        .map((e) => e.fileName),
  );

  String? evidencePath(String fileName) => _repository.evidencePath(fileName);
}
