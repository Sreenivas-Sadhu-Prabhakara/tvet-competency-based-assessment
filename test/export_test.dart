import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/domain/export.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';

import 'fixtures.dart';

/// The CSV is the centre's only backup, so it has to carry the corrections as
/// well as the lines they replaced.
void main() {
  test('a cell with a comma, a quote or a newline survives', () {
    expect(csvCell('plain'), 'plain');
    expect(csvCell('a,b'), '"a,b"');
    expect(csvCell('he said "no"'), '"he said ""no"""');
    expect(csvCell('two\nlines'), '"two\nlines"');
  });

  test('every line is exported, superseded ones included', () async {
    final h = TestHarness();
    final session = await h.readySession(units: 1);
    h.tick();
    await h.store.recordRating(
      sessionId: session,
      unitCode: 'FX-U1',
      itemCode: 'FX-U1#1',
      rating: Rating.observed,
    );
    final first = h.store.register.standingOfType<RatingRecorded>().single.id;
    h.tick();
    await h.store.recordRating(
      sessionId: session,
      unitCode: 'FX-U1',
      itemCode: 'FX-U1#1',
      rating: Rating.notObserved,
      correctsId: first,
      reason: 'ticked the wrong line',
    );

    final csv = registerCsv(h.store.register);
    final rows = csv.trim().split('\n');
    expect(rows.first, csvRow(registerCsvHeader));
    expect(rows.length, h.store.register.entries.length + 1);

    final supersededRow = rows.firstWhere((r) => r.contains(first));
    expect(supersededRow, contains('Fixture Candidate'));
    expect(supersededRow, contains('FIXTURE-Q1'));
    expect(supersededRow, contains('FX-U1#1'));

    // The correction names what it replaced and why.
    expect(csv, contains('ticked the wrong line'));
    expect(csv, contains('Rating corrected'));
    expect(csv, contains('Checklist loaded'));
    expect(csv, contains('Session opened'));
  });

  test('exported file names carry no candidate identifier', () {
    expect(
      registerCsvFileName('2026-12-15'),
      'assessment-register-2026-12-15.csv',
    );
    expect(
      summaryFileName('ses-m9x1-2', 3),
      'result-summary-ses-m9x1-2-copy3.txt',
    );
    expect(
      summaryFileName('../Maria Santos', 1),
      'result-summary-MariaSantos-copy1.txt',
    );
  });

  test(
    'the CSV goes out through the share sheet, not over a network',
    () async {
      final h = TestHarness();
      await h.readySession(units: 1);
      h.tick();
      expect(await h.store.exportRegisterCsv(), isNull);
      expect(h.device.shared.single, 'Assessment register backup');
    },
  );
}
