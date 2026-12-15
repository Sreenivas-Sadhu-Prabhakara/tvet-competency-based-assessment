import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/data/register_store.dart';
import 'package:tvet_assessment_recorder/domain/assessment.dart';
import 'package:tvet_assessment_recorder/domain/checklist.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';

import 'fixtures.dart';

/// The readiness engine. Its whole job is to make absence read as absence.
///
/// A unit with no checklist loaded must read as *no checklist loaded*. A unit
/// short of evidence must read as *evidence incomplete*. Neither may ever read
/// as a pass, and the engine must never produce a competency decision.
void main() {
  late TestHarness h;
  late String session;

  Future<void> setUpSession({int units = 2}) async {
    h = TestHarness();
    session = await h.readySession(units: units);
  }

  SessionProgress progress() => assessSession(h.store.register, session)!;
  UnitProgress unit(String code) =>
      progress().units.firstWhere((u) => u.unitCode == code);

  Future<void> rate(
    String unitCode,
    String itemCode, [
    Rating value = Rating.observed,
  ]) async {
    h.tick();
    final error = await h.store.recordRating(
      sessionId: session,
      unitCode: unitCode,
      itemCode: itemCode,
      rating: value,
    );
    expect(error, isNull);
  }

  Future<void> capture(String unitCode, {String itemCode = ''}) async {
    h.tick();
    final error = await h.store.captureEvidence(
      sessionId: session,
      unitCode: unitCode,
      itemCode: itemCode,
      kind: EvidenceKind.photo,
    );
    expect(error, isNull);
  }

  test('a session with nothing recorded says so, loudly', () async {
    await setUpSession();
    final p = progress();
    expect(p.checklistLoaded, isTrue);
    expect(p.units.length, 2);
    for (final u in p.units) {
      expect(u.state, UnitState.nothingRecorded);
      expect(u.decision, isNull);
      expect(u.headline, 'Nothing recorded yet');
    }
    expect(p.headline, contains('no decision recorded'));
    expect(p.anyGap, isTrue);
  });

  test(
    'a qualification with no checklist loaded is an absence, not a pass',
    () async {
      await setUpSession();
      // Replay the same register against a library that does not hold the
      // session's qualification — what a centre sees after a restore that left
      // the checklists behind.
      final stripped = Register(
        library: const ChecklistLibrary([]),
        entries: h.store.register.entries,
        settings: h.store.register.settings,
      );
      final p = assessSession(stripped, session)!;
      expect(p.checklistLoaded, isFalse);
      expect(p.units, isEmpty);
      expect(p.anyGap, isTrue);
      expect(p.headline, 'No checklist loaded for FIXTURE-Q1');
      expect(p.warnings.first, contains('No CBC checklist is loaded'));
      expect(p.warnings.first, contains('has no data for it'));
      // Nothing anywhere in the headline or warnings reads as a clean result.
      expect(p.headline.toUpperCase(), isNot(contains('COMPETENT')));
    },
  );

  test(
    'ratings go from incomplete to complete one criterion at a time',
    () async {
      await setUpSession(units: 1);
      expect(unit('FX-U1').itemsTotal, 2);

      await rate('FX-U1', 'FX-U1#1');
      expect(unit('FX-U1').state, UnitState.ratingsIncomplete);
      expect(unit('FX-U1').itemsRated, 1);
      expect(unit('FX-U1').unratedItemCodes, ['FX-U1-B']);

      await rate('FX-U1', 'FX-U1-B');
      expect(unit('FX-U1').unratedItemCodes, isEmpty);
      // Still not ready: criterion 1 has evidenceRequired in the fixture file.
      expect(unit('FX-U1').state, UnitState.evidenceIncomplete);
      expect(unit('FX-U1').itemsAwaitingEvidence, ['FX-U1#1']);
    },
  );

  test(
    'evidence required by the source document is tracked per criterion',
    () async {
      await setUpSession(units: 1);
      await rate('FX-U1', 'FX-U1#1');
      await rate('FX-U1', 'FX-U1-B');

      // Evidence for the unit as a whole does not satisfy a criterion that the
      // source document says needs its own.
      await capture('FX-U1');
      expect(unit('FX-U1').evidenceCount, 1);
      expect(unit('FX-U1').itemsAwaitingEvidence, ['FX-U1#1']);
      expect(unit('FX-U1').state, UnitState.evidenceIncomplete);

      await capture('FX-U1', itemCode: 'FX-U1#1');
      expect(unit('FX-U1').itemsAwaitingEvidence, isEmpty);
      expect(unit('FX-U1').state, UnitState.readyForDecision);
    },
  );

  test(
    "the centre's own evidence policy holds a unit back, and says whose it is",
    () async {
      await setUpSession(units: 2);
      await h.store.saveSettings(
        h.store.register.settings.copyWith(minEvidencePerUnit: 2),
      );
      await rate('FX-U2', 'FX-U2#1');
      await rate('FX-U2', 'FX-U2-B');
      expect(unit('FX-U2').state, UnitState.evidenceIncomplete);
      expect(unit('FX-U2').evidenceShortOfPolicy, isTrue);

      await capture('FX-U2');
      expect(unit('FX-U2').state, UnitState.evidenceIncomplete);
      await capture('FX-U2');
      expect(unit('FX-U2').evidenceShortOfPolicy, isFalse);
      expect(unit('FX-U2').state, UnitState.readyForDecision);
      expect(unit('FX-U2').minEvidencePerUnit, 2);
    },
  );

  test(
    '"ready for the assessor\'s decision" is about paperwork, not a person',
    () async {
      await setUpSession(units: 1);
      await rate('FX-U1', 'FX-U1#1');
      await rate('FX-U1', 'FX-U1-B');
      await capture('FX-U1', itemCode: 'FX-U1#1');
      final u = unit('FX-U1');
      expect(u.state, UnitState.readyForDecision);
      expect(u.decision, isNull);
      expect(u.headline.toUpperCase(), isNot(contains('COMPETENT')));
      expect(u.state.label, isNot(contains('Competent')));
    },
  );

  test('every criterion rated "not observed" is still only a rating', () async {
    await setUpSession(units: 1);
    await rate('FX-U1', 'FX-U1#1', Rating.notObserved);
    await rate('FX-U1', 'FX-U1-B', Rating.notObserved);
    await capture('FX-U1', itemCode: 'FX-U1#1');
    final u = unit('FX-U1');
    // The engine does not turn two "not observed" into "not yet competent".
    expect(u.state, UnitState.readyForDecision);
    expect(u.decision, isNull);
    expect(u.notObservedItemCodes, ['FX-U1#1', 'FX-U1-B']);
  });

  group("the decision is the assessor's", () {
    test(
      'it only appears once the assessor records it, in their name',
      () async {
        await setUpSession(units: 1);
        await rate('FX-U1', 'FX-U1#1');
        await rate('FX-U1', 'FX-U1-B');
        await capture('FX-U1', itemCode: 'FX-U1#1');
        expect(unit('FX-U1').decision, isNull);

        h.tick();
        expect(
          await h.store.recordDecision(
            sessionId: session,
            unitCode: 'FX-U1',
            decision: Decision.competent,
            assessorName: 'B. Reyes',
            assessorAccreditation: 'ACC-9',
            basis: 'observed the whole task',
          ),
          isNull,
        );
        final u = unit('FX-U1');
        expect(u.decision!.decision, Decision.competent);
        expect(u.decision!.assessorName, 'B. Reyes');
        expect(u.headline, 'COMPETENT — recorded by B. Reyes');
        expect(u.decisionOverGaps, isFalse);
      },
    );

    test('a decision with no assessor named is refused', () async {
      await setUpSession(units: 1);
      h.tick();
      expect(
        await h.store.recordDecision(
          sessionId: session,
          unitCode: 'FX-U1',
          decision: Decision.competent,
          assessorName: '   ',
        ),
        contains('name of the assessor'),
      );
    });

    test('a decision over an incomplete record is marked as such', () async {
      await setUpSession(units: 1);
      h.tick();
      expect(
        await h.store.recordDecision(
          sessionId: session,
          unitCode: 'FX-U1',
          decision: Decision.competent,
          assessorName: 'B. Reyes',
        ),
        isNull,
      );
      final u = unit('FX-U1');
      expect(u.decisionOverGaps, isTrue);
      expect(u.headline, contains('over an incomplete record'));
      expect(
        progress().warnings.any((w) => w.contains('still incomplete')),
        isTrue,
      );
    });

    test(
      'a decision against a unit the checklist does not hold is refused',
      () async {
        await setUpSession(units: 1);
        h.tick();
        expect(
          await h.store.recordDecision(
            sessionId: session,
            unitCode: 'NOT-A-UNIT',
            decision: Decision.competent,
            assessorName: 'B. Reyes',
          ),
          contains('not in the loaded checklist'),
        );
      },
    );

    test('an overall result with units still undecided is flagged', () async {
      await setUpSession(units: 2);
      h.tick();
      expect(
        await h.store.recordDecision(
          sessionId: session,
          decision: Decision.competent,
          assessorName: 'B. Reyes',
        ),
        isNull,
      );
      final p = progress();
      expect(p.overallDecision!.isOverall, isTrue);
      expect(p.unitsWithoutDecision.length, 2);
      expect(
        p.warnings.any((w) => w.contains('no decision recorded against them')),
        isTrue,
      );
      expect(p.headline, 'COMPETENT — recorded by B. Reyes');
    });

    test(
      'a corrected decision replaces the old one and keeps the trail',
      () async {
        await setUpSession(units: 1);
        h.tick();
        await h.store.recordDecision(
          sessionId: session,
          unitCode: 'FX-U1',
          decision: Decision.competent,
          assessorName: 'B. Reyes',
        );
        final first = unit('FX-U1').decision!.id;
        h.tick();
        expect(
          await h.store.recordDecision(
            sessionId: session,
            unitCode: 'FX-U1',
            decision: Decision.notYetCompetent,
            assessorName: 'B. Reyes',
            correctsId: first,
            reason: 'portfolio turned out to be another candidate’s',
          ),
          isNull,
        );
        expect(unit('FX-U1').decision!.decision, Decision.notYetCompetent);
        expect(h.store.register.isSuperseded(first), isTrue);
        expect(h.store.register.entryById(first), isNotNull);
      },
    );
  });

  test(
    'lines recorded against a unit the loaded edition dropped surface loudly',
    () async {
      await setUpSession(units: 2);
      await rate('FX-U2', 'FX-U2#1');
      h.tick();
      // A newer edition of the same qualification with only one unit.
      expect(
        await h.store.loadChecklistFromText(fixtureChecklistJson(units: 1)),
        isNull,
      );

      final p = progress();
      expect(
        p.warnings.any((w) => w.contains('does not contain')),
        isTrue,
        reason: p.warnings.toString(),
      );
      final orphan = p.units.firstWhere((u) => u.unitCode == 'FX-U2');
      expect(orphan.state, UnitState.noChecklistLoaded);
      expect(orphan.hasChecklist, isFalse);
      expect(orphan.itemsTotal, 0);
      // The rating is still in the record; it just cannot be shown against a
      // criterion. It must never read as a completed unit.
      expect(orphan.ratings.length, 1);
      expect(orphan.headline, 'No checklist loaded');
    },
  );

  test(
    'a date the centre typed that is not the day it was recorded is flagged',
    () async {
      h = TestHarness();
      await h.withAssessor();
      h.tick();
      await h.loadFixtureChecklist();
      h.tick();
      session = await h.store.openSession(
        candidateName: 'Fixture Candidate',
        candidateReference: 'REF-2',
        qualificationCode: 'FIXTURE-Q1',
        assessmentDate: '2026-12-01',
      );
      final p = progress();
      expect(p.session.assessmentDate, '2026-12-01');
      expect(p.session.recordedAt.substring(0, 10), '2026-12-15');
      expect(
        p.warnings.any(
          (w) => w.contains('not the day this session was opened'),
        ),
        isTrue,
      );
    },
  );

  test('a session that is not in the record returns nothing to show', () async {
    await setUpSession();
    expect(assessSession(h.store.register, 'ses-nope'), isNull);
  });

  test('an assessment date in the future is refused', () async {
    h = TestHarness();
    await h.withAssessor();
    h.tick();
    await h.loadFixtureChecklist();
    expect(
      () => h.store.openSession(
        candidateName: 'Fixture Candidate',
        candidateReference: 'REF-3',
        qualificationCode: 'FIXTURE-Q1',
        assessmentDate: '2027-01-01',
      ),
      throwsA(
        isA<RegisterException>().having(
          (e) => e.message,
          'message',
          contains('after today'),
        ),
      ),
    );
  });

  test('nothing can be recorded with no name against it', () async {
    h = TestHarness();
    expect(
      await h.store.loadChecklistFromText(fixtureChecklistJson()),
      RegisterStore.noOperator,
    );
    expect(h.store.canRecord, isFalse);
    expect(
      await h.store.recordRating(
        sessionId: 'ses-x',
        unitCode: 'FX-U1',
        itemCode: 'a',
        rating: Rating.observed,
      ),
      RegisterStore.noOperator,
    );
  });

  test(
    'evidence is not recorded when the tablet will not store the file',
    () async {
      h = TestHarness(storageFails: true);
      // Settings and the checklist still go into the in-app record, which is why
      // the home screen shouts that nothing is being kept.
      await h.withAssessor();
      h.tick();
      await h.loadFixtureChecklist(units: 1);
      h.tick();
      session = await h.store.openSession(
        candidateName: 'Fixture Candidate',
        candidateReference: 'REF-4',
        qualificationCode: 'FIXTURE-Q1',
        assessmentDate: '2026-12-15',
      );
      h.tick();
      final error = await h.store.captureEvidence(
        sessionId: session,
        unitCode: 'FX-U1',
        kind: EvidenceKind.photo,
      );
      expect(error, contains('could not be stored'));
      expect(error, contains('Nothing was recorded'));
      expect(progress().evidence, isEmpty);
    },
  );

  test(
    'evidence named in the record but missing from the store is reported',
    () async {
      await setUpSession(units: 1);
      await capture('FX-U1');
      expect(h.store.missingEvidence(session), isEmpty);
      h.repository.storedEvidence.clear();
      expect(h.store.missingEvidence(session).length, 1);
    },
  );

  test(
    'backing out of the camera records nothing and reports no error',
    () async {
      await setUpSession(units: 1);
      h.device.cancelCamera = true;
      h.tick();
      expect(
        await h.store.captureEvidence(
          sessionId: session,
          unitCode: 'FX-U1',
          kind: EvidenceKind.photo,
        ),
        isNull,
      );
      expect(progress().evidence, isEmpty);
    },
  );
}
