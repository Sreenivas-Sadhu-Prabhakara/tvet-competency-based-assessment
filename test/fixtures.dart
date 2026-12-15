import 'dart:convert';

import 'package:tvet_assessment_recorder/data/device.dart';
import 'package:tvet_assessment_recorder/data/register_repository.dart';
import 'package:tvet_assessment_recorder/data/register_store.dart';
import 'package:tvet_assessment_recorder/domain/checklist.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';

/// A checklist for a made-up qualification.
///
/// **None of this is TESDA content and none of it is transcribed from a real
/// CBC.** The codes, the titles and the criteria are invented for these tests,
/// and they are deliberately nothing like a real qualification title so that
/// nobody can mistake the fixture for a seed of real data. The app ships no
/// competency content at all; what is tested here is the engine around it.
Map<String, Object?> fixtureChecklistMap({
  String code = 'FIXTURE-Q1',
  int units = 2,
}) => {
  'formatVersion': 1,
  'qualifications': [
    {
      'code': code,
      'title': 'Fixture Qualification One (not a real qualification)',
      'trainingRegulations': 'Fixture TR, edition used by the test',
      'source': {
        'documentTitle': 'Fixture CBC (invented for tests)',
        'publisher': 'This test file',
        'version': 'test-1',
        'reference': 'fixtures.dart',
      },
      'units': [
        for (var u = 1; u <= units; u++)
          {
            'code': 'FX-U$u',
            'title': 'Fixture unit $u',
            'items': [
              {
                'text': 'Fixture criterion $u.1',
                'method': 'Observation (fixture)',
                'evidenceRequired': u == 1,
              },
              {'code': 'FX-U$u-B', 'text': 'Fixture criterion $u.2'},
            ],
          },
      ],
    },
  ],
};

String fixtureChecklistJson({String code = 'FIXTURE-Q1', int units = 2}) =>
    jsonEncode(fixtureChecklistMap(code: code, units: units));

/// A device that never touches hardware: the camera hands back a path, the
/// file browser hands back whatever JSON the test set, and sharing is counted.
class FakeDevice implements DeviceCapture {
  FakeDevice({this.checklistJson, this.cancelCamera = false});

  String? checklistJson;
  bool cancelCamera;

  /// Set to make [readChecklistFile] fail the way an unreadable file would.
  String? readFailure;

  final List<EvidenceKind> captured = [];
  final List<String> shared = [];

  @override
  Future<PickedMedia?> captureEvidence(EvidenceKind kind) async {
    if (cancelCamera) return null;
    captured.add(kind);
    return PickedMedia(
      path: '/fixture/source.${kind == EvidenceKind.photo ? 'jpg' : 'mp4'}',
      extension: kind == EvidenceKind.photo ? 'jpg' : 'mp4',
    );
  }

  @override
  Future<String?> readChecklistFile() async {
    if (readFailure != null) throw DeviceFailure(readFailure!);
    return checklistJson;
  }

  @override
  Future<void> share({
    required String subject,
    required String text,
    List<String> filePaths = const [],
  }) async {
    shared.add(subject);
  }
}

/// A store over an in-memory record, with a clock the test drives.
class TestHarness {
  TestHarness({DateTime? start, bool storageFails = false})
    : repository = InMemoryRegisterRepository(
        pretendStorageFails: storageFails,
      ),
      device = FakeDevice(),
      _at = start ?? DateTime.utc(2026, 12, 15, 9) {
    store = RegisterStore(repository, device, clock: () => _at);
  }

  final InMemoryRegisterRepository repository;
  final FakeDevice device;
  late final RegisterStore store;
  DateTime _at;

  /// Moves the clock forward. Nothing in the app can move it back.
  void tick([Duration by = const Duration(minutes: 1)]) => _at = _at.add(by);

  Future<void> withAssessor([String name = 'A. Assessor']) =>
      store.saveSettings(
        store.register.settings.copyWith(
          assessorName: name,
          assessorAccreditation: 'ACC-FIXTURE',
          centreName: 'Fixture Assessment Centre',
        ),
      );

  Future<String?> loadFixtureChecklist({int units = 2}) =>
      store.loadChecklistFromText(fixtureChecklistJson(units: units));

  /// Assessor set, checklist loaded, one session open. Returns the session id.
  Future<String> readySession({int units = 2}) async {
    await withAssessor();
    tick();
    final error = await loadFixtureChecklist(units: units);
    if (error != null) throw StateError(error);
    tick();
    return store.openSession(
      candidateName: 'Fixture Candidate',
      candidateReference: 'REF-1',
      qualificationCode: 'FIXTURE-Q1',
      assessmentDate: '2026-12-15',
    );
  }
}

/// The checklist as domain objects, for tests that do not need the store.
Qualification fixtureQualification({int units = 2}) => parseChecklistFile(
  fixtureChecklistMap(units: units),
  loadedBy: 'A. Assessor',
  loadedAt: '2026-12-15T09:00:00Z',
).single;
