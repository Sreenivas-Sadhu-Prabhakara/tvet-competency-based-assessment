import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';

/// The promises the record makes, tested on pure `lib/domain`.
///
/// This record decides whether somebody may work in their trade. It is
/// append-only, it cannot be back-dated, and a correction is a new line that
/// names the one it replaces and says why.
void main() {
  RatingRecorded rating({
    required String id,
    required String at,
    String by = 'A. Assessor',
    String item = 'FX-U1#1',
    Rating value = Rating.observed,
    String supersedes = '',
    String reason = '',
  }) => RatingRecorded(
    id: id,
    recordedAt: at,
    recordedBy: by,
    sessionId: 'ses-1',
    unitCode: 'FX-U1',
    itemCode: item,
    rating: value,
    supersedesId: supersedes,
    supersedeReason: reason,
  );

  final session = SessionOpened(
    id: 'ses-1',
    recordedAt: '2026-12-15T09:00:00Z',
    recordedBy: 'A. Assessor',
    candidateName: 'Fixture Candidate',
    candidateReference: 'REF-1',
    qualificationCode: 'FIXTURE-Q1',
    assessmentDate: '2026-12-15',
  );

  Register opened() => Register.empty.add(session);

  group('nothing is edited and nothing is removed', () {
    test('the register declares no way to change or drop a line', () {
      // Source-level, because the absence is the feature. If an edit or delete
      // path is ever added, this is where the argument has to be had.
      final source = File('lib/domain/register.dart').readAsStringSync();
      for (final banned in [
        'Register remove',
        'Register delete',
        'Register replace',
        'Register update',
        'void remove',
        'entries.removeAt',
        'entries.remove',
        'entries.clear',
      ]) {
        expect(
          source.contains(banned),
          isFalse,
          reason: 'lib/domain/register.dart declares "$banned"',
        );
      }
    });

    test('a superseded line stays in the register and in the audit trail', () {
      var r = opened()
          .add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'))
          .add(
            rating(
              id: 'rat-2',
              at: '2026-12-15T09:05:00Z',
              value: Rating.notObserved,
              supersedes: 'rat-1',
              reason: 'wrong criterion ticked',
            ),
          );
      expect(r.entries.length, 3);
      expect(r.entryById('rat-1'), isNotNull);
      expect(r.isSuperseded('rat-1'), isTrue);
      expect(r.standingOfType<RatingRecorded>().single.id, 'rat-2');

      // And it survives a save/reload: an audit trail that loses its
      // corrections is not an audit trail.
      r = Register.fromJson(r.toJson());
      expect(r.entries.length, 3);
      expect(r.isSuperseded('rat-1'), isTrue);
      expect(
        (r.entryById('rat-2')! as RatingRecorded).supersedeReason,
        'wrong criterion ticked',
      );
    });
  });

  group('the record cannot be back-dated', () {
    test('a line timed before the last one is refused', () {
      final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:05:00Z'));
      expect(
        () => r.add(rating(id: 'rat-2', at: '2026-12-15T09:04:59Z', item: 'b')),
        throwsA(
          isA<RegisterException>().having(
            (e) => e.message,
            'message',
            contains('cannot be back-dated'),
          ),
        ),
      );
    });

    test('a line timed at the same second is allowed', () {
      final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:05:00Z'));
      expect(
        () => r.add(rating(id: 'rat-2', at: '2026-12-15T09:05:00Z', item: 'b')),
        returnsNormally,
      );
    });

    test('a recording time this app did not write is refused', () {
      for (final bad in [
        '15/12/2026',
        '2026-12-15',
        '2026-12-15T09:00:00',
        '2026-13-01T00:00:00Z',
        '',
      ]) {
        expect(
          () => Register.empty.add(rating(id: 'rat-x', at: bad)),
          throwsA(isA<RegisterException>()),
          reason: 'accepted $bad',
        );
      }
    });
  });

  test('a line with nobody against it is refused', () {
    expect(
      () => Register.empty.add(
        rating(id: 'rat-1', at: '2026-12-15T09:00:00Z', by: '  '),
      ),
      throwsA(
        isA<RegisterException>().having(
          (e) => e.message,
          'message',
          contains('who is at the tablet'),
        ),
      ),
    );
  });

  test('the same id cannot be written twice', () {
    final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'));
    expect(
      () => r.add(rating(id: 'rat-1', at: '2026-12-15T09:02:00Z', item: 'b')),
      throwsA(isA<RegisterException>()),
    );
  });

  group('a correction is a new line that names the original', () {
    test('it must name an entry that exists', () {
      expect(
        () => opened().add(
          rating(
            id: 'rat-1',
            at: '2026-12-15T09:01:00Z',
            supersedes: 'rat-nope',
            reason: 'typo',
          ),
        ),
        throwsA(
          isA<RegisterException>().having(
            (e) => e.message,
            'message',
            contains('no entry rat-nope'),
          ),
        ),
      );
    });

    test('it must be the same kind of line', () {
      final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'));
      expect(
        () => r.add(
          DecisionRecorded(
            id: 'dec-1',
            recordedAt: '2026-12-15T09:02:00Z',
            recordedBy: 'A. Assessor',
            sessionId: 'ses-1',
            decision: Decision.competent,
            assessorName: 'A. Assessor',
            supersedesId: 'rat-1',
            supersedeReason: 'no',
          ),
        ),
        throwsA(
          isA<RegisterException>().having(
            (e) => e.message,
            'message',
            contains('same kind of line'),
          ),
        ),
      );
    });

    test('it must say why', () {
      final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'));
      expect(
        () => r.add(
          rating(id: 'rat-2', at: '2026-12-15T09:02:00Z', supersedes: 'rat-1'),
        ),
        throwsA(
          isA<RegisterException>().having(
            (e) => e.message,
            'message',
            contains('why this entry is being corrected'),
          ),
        ),
      );
    });

    test('the chain never forks: an entry is superseded once', () {
      final r = opened()
          .add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'))
          .add(
            rating(
              id: 'rat-2',
              at: '2026-12-15T09:02:00Z',
              supersedes: 'rat-1',
              reason: 'first correction',
            ),
          );
      expect(
        () => r.add(
          rating(
            id: 'rat-3',
            at: '2026-12-15T09:03:00Z',
            supersedes: 'rat-1',
            reason: 'second correction of the same line',
          ),
        ),
        throwsA(
          isA<RegisterException>().having(
            (e) => e.message,
            'message',
            contains('already been corrected'),
          ),
        ),
      );
    });

    test('a chain of three reads back oldest first', () {
      final r = opened()
          .add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'))
          .add(
            rating(
              id: 'rat-2',
              at: '2026-12-15T09:02:00Z',
              value: Rating.notObserved,
              supersedes: 'rat-1',
              reason: 'wrong line ticked',
            ),
          )
          .add(
            rating(
              id: 'rat-3',
              at: '2026-12-15T09:09:00Z',
              value: Rating.notApplicable,
              supersedes: 'rat-2',
              reason: 'criterion does not apply to this candidate',
            ),
          );

      for (final start in ['rat-1', 'rat-2', 'rat-3']) {
        expect(
          r.chainFor(start).map((e) => e.id).toList(),
          ['rat-1', 'rat-2', 'rat-3'],
          reason: 'chain read from $start',
        );
      }
      expect(
        r.standingOfType<RatingRecorded>().single.rating,
        Rating.notApplicable,
      );
      expect(r.standing.whereType<RatingRecorded>().length, 1);
      expect(r.entries.whereType<RatingRecorded>().length, 3);
      expect(r.chainFor('nope'), isEmpty);
    });

    test('a correction to a session shows the corrected details', () {
      var r = opened();
      r = r.add(
        SessionOpened(
          id: 'ses-2',
          recordedAt: '2026-12-15T10:00:00Z',
          recordedBy: 'A. Assessor',
          candidateName: 'Fixture Candidate (corrected spelling)',
          candidateReference: 'REF-1',
          qualificationCode: 'FIXTURE-Q1',
          assessmentDate: '2026-12-15',
          supersedesId: 'ses-1',
          supersedeReason: 'name was misspelled on the application',
        ),
      );
      expect(r.sessions.length, 1);
      expect(r.sessions.single.sessionId, 'ses-1');
      expect(
        r.sessions.single.candidateName,
        'Fixture Candidate (corrected spelling)',
      );
      expect(r.sessionById('ses-1'), isNotNull);
      // Both lines are still there.
      expect(r.entries.whereType<SessionOpened>().length, 2);
    });
  });

  group(
    'a second line about the same thing has to be declared a correction',
    () {
      test('a second rating for one criterion is refused', () {
        final r = opened().add(rating(id: 'rat-1', at: '2026-12-15T09:01:00Z'));
        expect(
          () => r.add(
            rating(
              id: 'rat-2',
              at: '2026-12-15T09:02:00Z',
              value: Rating.notObserved,
            ),
          ),
          throwsA(
            isA<RegisterException>().having(
              (e) => e.message,
              'message',
              contains('Correct that entry'),
            ),
          ),
        );
      });

      test('a second decision on one unit is refused', () {
        DecisionRecorded decision(
          String id,
          String at, {
          String supersedes = '',
        }) => DecisionRecorded(
          id: id,
          recordedAt: at,
          recordedBy: 'A. Assessor',
          sessionId: 'ses-1',
          unitCode: 'FX-U1',
          decision: Decision.competent,
          assessorName: 'A. Assessor',
          supersedesId: supersedes,
          supersedeReason: supersedes.isEmpty ? '' : 'reconsidered',
        );
        final r = opened().add(decision('dec-1', '2026-12-15T09:01:00Z'));
        expect(
          () => r.add(decision('dec-2', '2026-12-15T09:02:00Z')),
          throwsA(isA<RegisterException>()),
        );
        expect(
          () => r.add(
            decision('dec-2', '2026-12-15T09:02:00Z', supersedes: 'dec-1'),
          ),
          returnsNormally,
        );
      });

      test('many pieces of evidence for one unit are fine', () {
        var r = opened();
        for (var i = 1; i <= 3; i++) {
          r = r.add(
            EvidenceCaptured(
              id: 'ev-$i',
              recordedAt: '2026-12-15T09:0$i:00Z',
              recordedBy: 'A. Assessor',
              sessionId: 'ses-1',
              unitCode: 'FX-U1',
              kind: EvidenceKind.photo,
              fileName: 'ev-ev-$i.jpg',
            ),
          );
        }
        expect(r.standingOfType<EvidenceCaptured>().length, 3);
      });
    },
  );

  test('evidence file names carry nothing about the candidate', () {
    final name = evidenceFileName('ev-m9sd7f-4', 'JPG');
    expect(name, 'ev-ev-m9sd7f-4.jpg');
    expect(name.contains('Fixture'), isFalse);
    // Anything odd in the id or the extension is stripped, so a file name can
    // never be used to smuggle a name or a path in.
    expect(evidenceFileName('../ev 1/x y', 'jpg'), 'ev-ev1xy.jpg');
    expect(evidenceFileName('ev-1', ''), 'ev-ev-1.bin');
  });

  test('issued summary copies are counted, not overwritten', () {
    var r = opened();
    for (var i = 1; i <= 2; i++) {
      r = r.add(
        SummaryIssued(
          id: 'sum-$i',
          recordedAt: '2026-12-15T10:0$i:00Z',
          recordedBy: 'A. Assessor',
          sessionId: 'ses-1',
          copyNumber: i,
        ),
      );
    }
    expect(r.summaryCopies('ses-1'), 2);
    expect(r.summaryCopies('ses-other'), 0);
  });

  test('settings round-trip and the evidence policy is clamped', () {
    final r = Register.empty.withSettings(
      const Settings(centreName: 'Centre', minEvidencePerUnit: 3),
    );
    final back = Register.fromJson(r.toJson());
    expect(back.settings.centreName, 'Centre');
    expect(back.settings.minEvidencePerUnit, 3);
    expect(
      Settings.fromJson(const {'minEvidencePerUnit': 999}).minEvidencePerUnit,
      20,
    );
  });

  test('a stored record that is not a record is refused, not guessed at', () {
    expect(() => Register.fromJson('nope'), throwsA(isA<FormatException>()));
    expect(() => Register.fromJson(const {}), throwsA(isA<FormatException>()));
    expect(
      () => Register.fromJson(const {
        'entries': [
          {'type': 'SomethingElse'},
        ],
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
