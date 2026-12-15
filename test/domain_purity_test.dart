import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` holds the whole of the logic and must stay runnable without a
/// device, so this test fails the build if a Flutter or platform import ever
/// creeps into it. It also fails the build if anything anywhere in `lib/`
/// reaches for the network: an assessment record full of candidates' photos
/// must have nowhere to go.
void main() {
  final domain = Directory('lib/domain');

  test('the domain directory exists and holds the rules', () {
    expect(domain.existsSync(), isTrue);
    final files = domain
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files.length, greaterThanOrEqualTo(5));
  });

  test('no file in lib/domain imports Flutter or anything platform-bound', () {
    const banned = <String>[
      'package:flutter/',
      'package:flutter_test/',
      'dart:ui',
      'dart:io',
      'package:path_provider/',
      'package:image_picker/',
      'package:file_selector/',
      'package:share_plus/',
    ];

    final offences = <String>[];
    for (final file in domain.listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final line in file.readAsStringSync().split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
          continue;
        }
        for (final needle in banned) {
          if (trimmed.contains(needle)) offences.add('${file.path}: $trimmed');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('no file anywhere in lib makes a network call', () {
    const banned = <String>[
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
    ];
    final offences = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${entity.path}: $needle');
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing in lib can turn ratings into a competency decision', () {
    // The assessor judges; the tool records. If somebody ever adds a helper
    // that derives an outcome, this test is the place it should be argued out.
    final assessment = File('lib/domain/assessment.dart').readAsStringSync();
    expect(
      assessment.contains('Decision.competent'),
      isFalse,
      reason:
          'assessment.dart must never construct or choose a Decision; it '
          'reports what is recorded and what is missing.',
    );
    expect(assessment.contains('Decision.notYetCompetent'), isFalse);
  });

  test('the Result Summary layout lives in exactly one file', () {
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('result_summary.dart')) continue;
      if (entity.readAsStringSync().contains(
        'COMPETENCY ASSESSMENT RESULT SUMMARY',
      )) {
        hits.add(entity.path);
      }
    }
    expect(
      hits,
      isEmpty,
      reason: 'the sheet is laid out in lib/domain/result_summary.dart only',
    );
  });

  test('the app ships no checklist content of its own', () {
    // A bundled asset would be competency content shipped by this tool. There
    // must not be one: the centre loads its own file.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      RegExp(r'^\s{2}assets:', multiLine: true).hasMatch(pubspec),
      isFalse,
      reason: 'no bundled assets, so no bundled checklist can creep in',
    );
    expect(pubspec.contains('google_fonts'), isFalse);
    expect(
      RegExp(r'^\s{2}fonts:', multiLine: true).hasMatch(pubspec),
      isFalse,
      reason: 'no bundled or downloaded fonts',
    );
  });
}
