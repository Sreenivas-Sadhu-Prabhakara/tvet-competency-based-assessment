import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/domain/checklist.dart';

import 'fixtures.dart';

/// The loader. Everything it refuses, it refuses loudly and completely: a
/// half-read checklist would show on screen as a candidate who has been fully
/// assessed.
void main() {
  Map<String, Object?> file([
    Map<String, Object?> Function(Map<String, Object?>)? edit,
  ]) {
    final m = fixtureChecklistMap();
    return edit == null ? m : edit(m);
  }

  Map<String, Object?> firstQualification(Map<String, Object?> m) =>
      (m['qualifications'] as List).first as Map<String, Object?>;

  List<Object?> unitsOf(Map<String, Object?> m) =>
      firstQualification(m)['units'] as List;

  List<Qualification> load(Map<String, Object?> m) => parseChecklistFile(
    m,
    loadedBy: 'A. Assessor',
    loadedAt: '2026-12-15T09:00:00Z',
  );

  test('a good file loads with the stamp the tool put on it', () {
    final q = load(file()).single;
    expect(q.code, 'FIXTURE-Q1');
    expect(q.units.length, 2);
    expect(q.itemCount, 4);
    expect(q.source.publisher, 'This test file');
    expect(q.source.version, 'test-1');
    // The tool stamps who loaded it and when; the file cannot claim either.
    expect(q.source.loadedBy, 'A. Assessor');
    expect(q.source.loadedAt, '2026-12-15T09:00:00Z');
  });

  test('a file cannot forge who loaded it or when', () {
    final m = file((m) {
      firstQualification(m)['source'] = {
        ...firstQualification(m)['source']! as Map<String, Object?>,
        'loadedBy': 'Somebody Else',
        'loadedAt': '2001-01-01T00:00:00Z',
      };
      return m;
    });
    final q = load(m).single;
    expect(q.source.loadedBy, 'A. Assessor');
    expect(q.source.loadedAt, '2026-12-15T09:00:00Z');
  });

  test('criteria without a code get a stable one from their unit', () {
    final q = load(file()).single;
    expect(q.units.first.items.first.code, 'FX-U1#1');
    expect(q.units.first.items[1].code, 'FX-U1-B');
  });

  test('evidenceRequired comes only from the file', () {
    final q = load(file()).single;
    expect(q.units.first.items.first.evidenceRequired, isTrue);
    expect(q.units.first.items[1].evidenceRequired, isFalse);
    expect(q.units[1].items.first.evidenceRequired, isFalse);
  });

  group('a file that is wrong loads nothing, and says where', () {
    void refuses(
      String what,
      Map<String, Object?> Function(Map<String, Object?>) edit,
      String expectedPath,
    ) {
      test(what, () {
        expect(
          () => load(file(edit)),
          throwsA(
            isA<ChecklistFormatException>().having(
              (e) => e.path,
              'path',
              expectedPath,
            ),
          ),
        );
      });
    }

    refuses('no source block', (m) {
      firstQualification(m).remove('source');
      return m;
    }, 'qualifications[0].source');

    refuses('a source with no publisher', (m) {
      (firstQualification(m)['source']! as Map<String, Object?>).remove(
        'publisher',
      );
      return m;
    }, 'qualifications[0].source.publisher');

    refuses('a source with a blank version', (m) {
      (firstQualification(m)['source']! as Map<String, Object?>)['version'] =
          '  ';
      return m;
    }, 'qualifications[0].source.version');

    refuses('no Training Regulations stated', (m) {
      firstQualification(m).remove('trainingRegulations');
      return m;
    }, 'qualifications[0].trainingRegulations');

    refuses('a qualification with no units', (m) {
      firstQualification(m)['units'] = <Object?>[];
      return m;
    }, 'qualifications[0].units');

    refuses('a unit with no criteria', (m) {
      (unitsOf(m).first as Map<String, Object?>)['items'] = <Object?>[];
      return m;
    }, 'qualifications[0].units[0].items');

    refuses('a criterion with no text', (m) {
      ((unitsOf(m).first as Map<String, Object?>)['items']! as List).first = {
        'method': 'Observation',
      };
      return m;
    }, 'qualifications[0].units[0].items[0].text');

    refuses(
      'evidenceRequired that is not a yes or a no',
      (m) {
        (((unitsOf(m).first as Map<String, Object?>)['items']! as List).first
                as Map<String, Object?>)['evidenceRequired'] =
            'yes';
        return m;
      },
      'qualifications[0].units[0].items[0].evidenceRequired',
    );

    refuses('two units with the same code', (m) {
      unitsOf(m).add({
        'code': 'FX-U1',
        'title': 'Duplicate',
        'items': [
          {'text': 'x'},
        ],
      });
      return m;
    }, 'qualifications[0].units[2].code');

    refuses('an empty qualification list', (m) {
      m['qualifications'] = <Object?>[];
      return m;
    }, 'qualifications');

    refuses('no qualification list at all', (m) {
      m.remove('qualifications');
      return m;
    }, 'qualifications');

    refuses('a format version this app does not read', (m) {
      m['formatVersion'] = 99;
      return m;
    }, 'formatVersion');
  });

  test('two qualifications with the same code are refused', () {
    final dup = {
      'formatVersion': 1,
      'qualifications': [
        firstQualification(fixtureChecklistMap()),
        firstQualification(fixtureChecklistMap()),
      ],
    };
    expect(
      () => load(dup),
      throwsA(
        isA<ChecklistFormatException>().having(
          (e) => e.path,
          'path',
          'qualifications[1].code',
        ),
      ),
    );
  });

  test('the template shipped in the repo is valid JSON and loads nothing', () {
    final decoded = jsonDecode(
      File('checklists/template.json').readAsStringSync(),
    );
    // It is empty on purpose: the app ships no competency content, so loading
    // the template must refuse loudly rather than appear to work.
    expect(
      () => parseChecklistFile(
        decoded,
        loadedBy: 'A. Assessor',
        loadedAt: '2026-12-15T09:00:00Z',
      ),
      throwsA(
        isA<ChecklistFormatException>().having(
          (e) => e.message,
          'message',
          'the file holds no qualifications',
        ),
      ),
    );
  });

  test('loading anonymously is refused', () {
    expect(
      () => parseChecklistFile(
        fixtureChecklistMap(),
        loadedBy: '   ',
        loadedAt: '2026-12-15T09:00:00Z',
      ),
      throwsA(isA<ChecklistFormatException>()),
    );
  });

  test('a qualification that was never loaded is absent, not empty', () {
    const library = ChecklistLibrary.empty;
    expect(library.isEmpty, isTrue);
    // Null, so every caller has to say "not in this tool's data" rather than
    // show an empty, healthy-looking unit list.
    expect(library.byCode('FIXTURE-Q1'), isNull);
  });

  test('loading a newer edition replaces only that qualification', () {
    final first = load(file()).single;
    final other = load(
      file((m) {
        firstQualification(m)['code'] = 'FIXTURE-Q2';
        return m;
      }),
    ).single;
    var library = ChecklistLibrary.empty
        .withQualification(first)
        .withQualification(other);
    expect(library.qualifications.length, 2);

    final newer = load(
      file((m) {
        (firstQualification(m)['source']! as Map<String, Object?>)['version'] =
            'test-2';
        unitsOf(m).removeLast();
        return m;
      }),
    ).single;
    library = library.withQualification(newer);
    expect(library.qualifications.length, 2);
    expect(library.byCode('FIXTURE-Q1')!.source.version, 'test-2');
    expect(library.byCode('FIXTURE-Q1')!.units.length, 1);
    expect(library.byCode('FIXTURE-Q2')!.units.length, 2);
  });

  test('a loaded checklist survives a save and reload unchanged', () {
    final q = fixtureQualification();
    final round = ChecklistLibrary.fromJson(
      ChecklistLibrary.empty.withQualification(q).toJson(),
    );
    final back = round.byCode('FIXTURE-Q1')!;
    expect(back.units.length, q.units.length);
    expect(back.itemCount, q.itemCount);
    expect(back.source.oneLine, q.source.oneLine);
    expect(back.units.first.items.first.evidenceRequired, isTrue);
  });
}
