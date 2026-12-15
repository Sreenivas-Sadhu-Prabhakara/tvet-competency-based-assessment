/// The Competency Assessment Result Summary — **this tool's own working
/// layout**, and the only file that holds it.
///
/// TESDA prescribes the forms an assessment centre submits. The layout below
/// is NOT one of them and is not a transcription of one: it is a plain-text
/// working sheet this tool lays out so a centre can read back everything it
/// recorded. It must be checked against TESDA's current prescribed form before
/// anything is submitted, and the sheet says so on its own first lines, in the
/// UI, in the README and on the explainer page.
///
/// Everything printed here is either something a person entered or something
/// replayed from the register. The sheet contains no judgement of this tool's
/// own: where the assessor has recorded a decision it is printed with their
/// name against it, and where they have not, the line reads "no decision
/// recorded" — never a blank that could be mistaken for a pass.
library;

import 'assessment.dart';
import 'checklist.dart';
import 'dates.dart';
import 'register.dart';

/// Characters per line. 72 prints on A4 and on a plain-text print-out.
const int summaryWidth = 72;

/// The sentence that must appear on every copy. Kept as a constant so it
/// cannot drift between the sheet, the screen and the docs.
const String layoutDisclaimer =
    'LAYOUT NOTICE: this sheet is this app’s own working layout, not a '
    'TESDA form. Check it against TESDA’s current prescribed Competency '
    'Assessment Result Summary before submitting anything.';

String _rule([String ch = '-']) => ch * summaryWidth;

/// `Label.................. value`, wrapping the value when it is long.
String _field(String label, String value) {
  final v = value.trim().isEmpty ? '(not entered)' : value.trim();
  final head = '$label: ';
  if (head.length + v.length <= summaryWidth) return '$head$v';
  return '$head\n${_wrap(v, indent: 2)}';
}

String _wrap(String text, {int indent = 0, int? width}) {
  final limit = (width ?? summaryWidth) - indent;
  final pad = ' ' * indent;
  final out = <String>[];
  for (final paragraph in text.split('\n')) {
    var line = '';
    for (final word in paragraph.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      if (line.isEmpty) {
        line = word;
      } else if (line.length + 1 + word.length <= limit) {
        line = '$line $word';
      } else {
        out.add('$pad$line');
        line = word;
      }
    }
    out.add('$pad$line');
  }
  return out.join('\n');
}

/// Builds the sheet for one session.
///
/// [copyNumber] is which copy this is (1 for the first). [generatedAt] is a
/// recording timestamp from the tool's own clock.
String resultSummary(
  Register register,
  SessionProgress progress, {
  required int copyNumber,
  required String generatedAt,
}) {
  final s = progress.session;
  final settings = register.settings;
  final q = progress.qualification;
  final b = StringBuffer();

  b.writeln(_rule('='));
  b.writeln(_centre('COMPETENCY ASSESSMENT RESULT SUMMARY'));
  b.writeln(_centre('(working sheet — see the layout notice below)'));
  b.writeln(_rule('='));
  b.writeln(_wrap(layoutDisclaimer));
  b.writeln(_rule());

  b.writeln(_field('Assessment centre', settings.centreName));
  b.writeln(
    _field(
      'Centre accreditation (as stated)',
      settings.centreAccreditation.isEmpty
          ? ''
          : '${settings.centreAccreditation} (not verified by this app)',
    ),
  );
  b.writeln(_rule());

  b.writeln(_field('Candidate', s.candidateName));
  b.writeln(_field('Candidate reference (centre’s own)', s.candidateReference));
  b.writeln(_field('Qualification code', s.qualificationCode));
  b.writeln(_field('Qualification title', q?.title ?? '(no checklist loaded)'));
  b.writeln(
    _field(
      'Training Regulations stated by the centre',
      q?.trainingRegulations ?? '(no checklist loaded)',
    ),
  );
  b.writeln(_field('Venue', s.venue));
  b.writeln(_rule());

  b.writeln(_field('Assessment date entered by the centre', s.assessmentDate));
  b.writeln(
    _field('Session opened in this app at', readableTimestamp(s.recordedAt)),
  );
  b.writeln(_field('Opened by', s.recordedBy));
  b.writeln(
    _field(
      'Assessor named on the session',
      s.assessorName.isEmpty
          ? ''
          : '${s.assessorName}'
                '${s.assessorAccreditation.isEmpty ? '' : ', accreditation '
                          '${s.assessorAccreditation} (not verified by this app)'}',
    ),
  );
  b.writeln(_rule());

  b.writeln('CHECKLIST LOADED FOR THIS QUALIFICATION');
  if (q == null) {
    b.writeln(
      _wrap(
        'NONE. This app holds no CBC checklist for '
        '"${s.qualificationCode}". Nothing below was checked against any '
        'checklist.',
        indent: 2,
      ),
    );
  } else {
    b.writeln(_wrap(q.source.oneLine, indent: 2));
    b.writeln(
      _wrap(
        'Loaded by ${q.source.loadedBy} at '
        '${readableTimestamp(q.source.loadedAt)}; '
        '${q.units.length} unit(s), ${q.itemCount} criteria. Transcribed by '
        'the centre from the document named above — this app ships no '
        'competency content of its own.',
        indent: 2,
      ),
    );
  }
  b.writeln(_rule());

  b.writeln('UNITS OF COMPETENCY');
  if (progress.units.isEmpty) {
    b.writeln(_wrap('No units to report.', indent: 2));
  }
  for (final u in progress.units) {
    b.writeln('');
    b.writeln(_wrap('${u.unitCode}  ${u.unitTitle}'));
    if (u.hasChecklist) {
      b.writeln(
        '  Criteria rated: ${u.itemsRated} of ${u.itemsTotal}'
        '${u.unratedItemCodes.isEmpty ? '' : '  (unrated: ${u.unratedItemCodes.length})'}',
      );
      b.writeln(
        '  Evidence captured: ${u.evidenceCount} '
        '(centre asks for ${u.minEvidencePerUnit} per unit)',
      );
      if (u.notObservedItemCodes.isNotEmpty) {
        b.writeln(
          _wrap(
            'Rated not observed: ${u.notObservedItemCodes.join(', ')}',
            indent: 2,
          ),
        );
      }
      if (u.unratedItemCodes.isNotEmpty) {
        b.writeln(
          _wrap(
            'No rating recorded: ${u.unratedItemCodes.join(', ')}',
            indent: 2,
          ),
        );
      }
      if (u.itemsAwaitingEvidence.isNotEmpty) {
        b.writeln(
          _wrap(
            'Evidence required by the source document and not captured: '
            '${u.itemsAwaitingEvidence.join(', ')}',
            indent: 2,
          ),
        );
      }
      b.writeln('  Record state: ${u.state.label}');
    } else {
      b.writeln(
        _wrap(
          'NO CHECKLIST LOADED for this unit. Lines recorded against it could '
          'not be shown against any criterion.',
          indent: 2,
        ),
      );
    }

    final d = u.decision;
    if (d == null) {
      b.writeln('  Assessor’s decision: NO DECISION RECORDED');
    } else {
      b.writeln('  Assessor’s decision: ${d.decision.label}');
      b.writeln(
        _wrap(
          'recorded by ${d.assessorName}'
          '${d.assessorAccreditation.isEmpty ? '' : ' (accreditation '
                    '${d.assessorAccreditation}, not verified by this app)'} '
          'at ${readableTimestamp(d.recordedAt)}',
          indent: 4,
        ),
      );
      if (d.basis.isNotEmpty) {
        b.writeln(_wrap('basis: ${d.basis}', indent: 4));
      }
      if (u.decisionOverGaps) {
        b.writeln(
          _wrap(
            'RECORDED OVER AN INCOMPLETE RECORD (${u.state.label}).',
            indent: 4,
          ),
        );
      }
    }
  }
  b.writeln(_rule());

  b.writeln('OVERALL RESULT');
  final o = progress.overallDecision;
  if (o == null) {
    b.writeln(
      _wrap(
        'NO OVERALL RESULT RECORDED. This app does not work one out: the '
        'competency decision is the accredited assessor’s and has to be '
        'recorded as theirs.',
        indent: 2,
      ),
    );
  } else {
    b.writeln('  ${o.decision.label}');
    b.writeln(
      _wrap(
        'recorded by ${o.assessorName}'
        '${o.assessorAccreditation.isEmpty ? '' : ' (accreditation '
                  '${o.assessorAccreditation}, not verified by this app)'} '
        'at ${readableTimestamp(o.recordedAt)}',
        indent: 4,
      ),
    );
    if (o.basis.isNotEmpty) b.writeln(_wrap('basis: ${o.basis}', indent: 4));
  }
  b.writeln(_rule());

  if (progress.warnings.isNotEmpty) {
    b.writeln('POINTS A READER MUST NOT MISS');
    for (final w in progress.warnings) {
      b.writeln(_wrap('* $w', indent: 2));
    }
    b.writeln(_rule());
  }

  b.writeln('EVIDENCE HELD ON THIS TABLET');
  if (progress.evidence.isEmpty) {
    b.writeln(_wrap('None captured in this session.', indent: 2));
  } else {
    for (final e in progress.evidence) {
      b.writeln(
        _wrap(
          '${e.kind.label} ${e.fileName} — unit ${e.unitCode}'
          '${e.itemCode.isEmpty ? '' : ', criterion ${e.itemCode}'}'
          '${e.caption.isEmpty ? '' : ' — ${e.caption}'}',
          indent: 2,
        ),
      );
    }
    b.writeln(
      _wrap(
        'The files themselves stay in this app’s private folder on this '
        'tablet and are not attached to this sheet. They are photographs and '
        'video of a person: treat them as personal data.',
        indent: 2,
      ),
    );
  }
  b.writeln(_rule());

  b.writeln('SIGNATURES');
  b.writeln('  Candidate: ______________________________  Date: ____________');
  b.writeln('  Assessor:  ______________________________  Date: ____________');
  b.writeln(
    _wrap(
      'Signing this working sheet is not a submission to TESDA and does not '
      'certify anybody. Certification is TESDA’s.',
      indent: 2,
    ),
  );
  b.writeln(_rule('='));
  b.writeln(
    'Copy $copyNumber  ·  produced by this app at '
    '${readableTimestamp(generatedAt)}',
  );
  b.writeln(_wrap(layoutDisclaimer));
  b.writeln(_rule('='));
  return b.toString();
}

String _centre(String text) {
  if (text.length >= summaryWidth) return text;
  final pad = (summaryWidth - text.length) ~/ 2;
  return '${' ' * pad}$text';
}

/// One line naming the qualification a checklist was loaded for, for the
/// checklist screen and the audit list.
String checklistStampLine(Qualification q) =>
    '${q.code} · ${q.units.length} units · ${q.itemCount} criteria '
    '· ${q.source.oneLine}';

/// The dates a reader should compare, as one short line.
String recordedVersusAsserted(SessionOpened s) =>
    'Entered assessment date ${s.assessmentDate.isEmpty ? '(none)' : s.assessmentDate}'
    ' · recorded in app ${dayOfTimestamp(s.recordedAt)}';
