import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/domain/assessment.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';
import 'package:tvet_assessment_recorder/domain/result_summary.dart';

import 'fixtures.dart';

/// The sheet. It must say what it is, show the checklist it was built against,
/// attribute every decision to the assessor who made it, and never leave a
/// blank where a reader could imagine a pass.
void main() {
  late TestHarness h;
  late String session;

  /// The sheet wraps at [summaryWidth], so a phrase may be split across lines.
  /// Checks about wording run against the text with its line breaks collapsed.
  String flat(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

  Future<String> sheet() async => resultSummary(
    h.store.register,
    assessSession(h.store.register, session)!,
    copyNumber: 1,
    generatedAt: h.store.now(),
  );

  setUp(() async {
    h = TestHarness();
    session = await h.readySession(units: 2);
  });

  test('every copy carries the layout notice, on the sheet itself', () async {
    final text = await sheet();
    expect(flat(text), contains('COMPETENCY ASSESSMENT RESULT SUMMARY'));
    expect(flat(text), contains('working sheet'));
    // Twice: at the top and at the foot, so a photographed middle page still
    // cannot be mistaken for a TESDA form.
    expect(layoutDisclaimer, contains('not a TESDA form'));
    expect(
      layoutDisclaimer.split(' ').length,
      greaterThan(10),
      reason: 'the notice is a sentence, not a word',
    );
    expect('\n$text'.split('this app’s own working layout').length - 1, 2);
  });

  test(
    'it names the checklist it was built against, with its version',
    () async {
      final text = await sheet();
      expect(flat(text), contains('CHECKLIST LOADED FOR THIS QUALIFICATION'));
      expect(flat(text), contains('Fixture CBC (invented for tests)'));
      expect(flat(text), contains('test-1'));
      expect(flat(text), contains('Loaded by A. Assessor'));
      expect(flat(text), contains('ships no'));
    },
  );

  test('a unit with no decision says so, it is never left blank', () async {
    final text = await sheet();
    expect('\n$text'.split('NO DECISION RECORDED').length - 1, 2);
    expect(flat(text), contains('NO OVERALL RESULT RECORDED'));
    expect(flat(text), contains('does not work one out'));
  });

  test('no checklist loaded prints as an absence, not an empty pass', () async {
    final stripped = Register(
      entries: h.store.register.entries,
      settings: h.store.register.settings,
    );
    final text = resultSummary(
      stripped,
      assessSession(stripped, session)!,
      copyNumber: 1,
      generatedAt: '2026-12-15T10:00:00Z',
    );
    expect(flat(text), contains('NONE. This app holds no CBC checklist'));
    expect(
      flat(text),
      contains('Nothing below was checked against any checklist'),
    );
    expect(flat(text), contains('No units to report'));
    expect(flat(text), contains('NO OVERALL RESULT RECORDED'));
  });

  test('a recorded decision is printed in the assessor’s name', () async {
    h.tick();
    await h.store.recordRating(
      sessionId: session,
      unitCode: 'FX-U1',
      itemCode: 'FX-U1#1',
      rating: Rating.observed,
    );
    h.tick();
    await h.store.recordDecision(
      sessionId: session,
      unitCode: 'FX-U1',
      decision: Decision.competent,
      assessorName: 'B. Reyes',
      assessorAccreditation: 'ACC-9',
      basis: 'observed the full task twice',
    );
    final text = await sheet();
    expect(flat(text), contains('Assessor’s decision: COMPETENT'));
    expect(flat(text), contains('recorded by B. Reyes'));
    expect(flat(text), contains('ACC-9'));
    expect(flat(text), contains('not verified by this app'));
    expect(flat(text), contains('basis: observed the full task twice'));
    expect(flat(text), contains('RECORDED OVER AN INCOMPLETE RECORD'));
    expect(flat(text), contains('No rating recorded: FX-U1-B'));
  });

  test('the two kinds of date are printed separately and labelled', () async {
    final text = await sheet();
    expect(
      flat(text),
      contains('Assessment date entered by the centre: 2026-12-15'),
    );
    expect(
      flat(text),
      contains('Session opened in this app at: 2026-12-15 09:02 UTC'),
    );
  });

  test(
    'it reports evidence by file name and says where the files are',
    () async {
      h.tick();
      await h.store.captureEvidence(
        sessionId: session,
        unitCode: 'FX-U1',
        kind: EvidenceKind.video,
        caption: 'task performance',
      );
      final text = await sheet();
      expect(flat(text), contains('EVIDENCE HELD ON THIS TABLET'));
      expect(flat(text), contains('Video ev-'));
      expect(flat(text), contains('task performance'));
      expect(flat(text), contains('stay in this app’s private folder'));
      expect(flat(text), contains('personal data'));
      // The candidate's name is in the header, never in a file name.
      final evidenceLine = text
          .split('\n')
          .firstWhere((l) => l.contains('Video ev-'));
      expect(evidenceLine.contains('Fixture Candidate'), isFalse);
    },
  );

  test('nothing wraps past the stated width', () async {
    h.tick();
    await h.store.recordDecision(
      sessionId: session,
      decision: Decision.notYetCompetent,
      assessorName:
          'A very long assessor name indeed, of the sort that would '
          'otherwise run off the end of the printed line',
      basis: 'A basis long enough to need wrapping: ${'detail ' * 20}',
    );
    final text = await sheet();
    for (final line in text.split('\n')) {
      expect(
        line.length,
        lessThanOrEqualTo(summaryWidth),
        reason: 'line too long: $line',
      );
    }
  });

  test('a signature on the sheet is not a submission', () async {
    final text = await sheet();
    expect(flat(text), contains('SIGNATURES'));
    expect(flat(text), contains('is not a submission to TESDA'));
    expect(flat(text), contains('does not certify anybody'));
  });

  test('the copy number is on the sheet', () async {
    final progress = assessSession(h.store.register, session)!;
    final second = resultSummary(
      h.store.register,
      progress,
      copyNumber: 2,
      generatedAt: '2026-12-15T11:00:00Z',
    );
    expect(second, contains('Copy 2'));
  });

  test('issuing a copy records it and hands it to the share sheet', () async {
    h.tick();
    expect(await h.store.issueSummary(session, handedTo: 'candidate'), isNull);
    expect(h.store.register.summaryCopies(session), 1);
    expect(h.device.shared.length, 1);
    final issued = h.store.register.standingOfType<SummaryIssued>().single;
    expect(issued.copyNumber, 1);
    expect(issued.handedTo, 'candidate');

    h.tick();
    await h.store.issueSummary(session);
    expect(h.store.register.summaryCopies(session), 2);
  });

  test('a preview of a session that is not there says so', () {
    expect(
      h.store.previewSummary('ses-nope'),
      contains('is not in this record'),
    );
  });
}
