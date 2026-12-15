import 'dart:convert';
import 'dart:io';

import '../domain/register.dart';

/// Where the record and its evidence live. Nothing here opens a socket: there
/// is no server, no sync and no upload path in this app at all.
abstract class RegisterRepository {
  /// Whether anything written survives the app closing.
  bool get isPersistent;

  /// Opens the stored record. The second value is a note to show the user when
  /// the stored file could not be read — it is moved aside, never overwritten,
  /// because the only copy of an assessment record must not be destroyed by
  /// the next save.
  (Register, String?) load();

  Future<bool> save(Register register);

  /// Copies a photo or video from [sourcePath] into the evidence store under
  /// [fileName]. Returns false if it could not be stored, so the caller can
  /// refuse to write an evidence line for a file that is not there.
  Future<bool> storeEvidenceFrom(String sourcePath, String fileName);

  /// A path another app on this tablet can be handed, or null when the file is
  /// not on disk.
  String? evidencePath(String fileName);

  /// Evidence named in the record but missing from the store.
  List<String> missingEvidence(Iterable<String> fileNames);

  /// Writes a file for the share sheet (Result Summary, CSV) and returns its
  /// path, or null when there is nowhere to write it.
  Future<String?> writeShareFile(String fileName, String content);

  /// A short, plain description of where the record is kept, for the settings
  /// screen — a centre has to know which folder holds its candidates' photos.
  String get locationDescription;
}

/// The real one: `assessment-record.json` and an `evidence/` folder in the
/// app's own private directory.
class FileRegisterRepository implements RegisterRepository {
  FileRegisterRepository(this.root);

  final Directory root;

  File get _recordFile => File('${root.path}/assessment-record.json');
  Directory get _evidence => Directory('${root.path}/evidence');
  Directory get _outbox => Directory('${root.path}/outbox');

  @override
  bool get isPersistent => true;

  @override
  String get locationDescription =>
      '${root.path} — this app’s private folder on this tablet. '
      'assessment-record.json holds the register; evidence/ holds the photos '
      'and video.';

  @override
  (Register, String?) load() {
    final f = _recordFile;
    if (!f.existsSync()) return (Register.empty, null);
    try {
      return (Register.fromJson(jsonDecode(f.readAsStringSync())), null);
    } on Object catch (e) {
      final aside =
          '${root.path}/assessment-record.unreadable-'
          '${DateTime.now().millisecondsSinceEpoch}.json';
      try {
        f.renameSync(aside);
      } on FileSystemException {
        return (
          Register.empty,
          'The stored assessment record could not be read ($e) and could not '
              'be moved aside either. Do not record anything until somebody '
              'has looked at ${f.path}.',
        );
      }
      return (
        Register.empty,
        'The stored assessment record could not be read ($e). It was kept as '
            '$aside and NOT overwritten. The app has started with an empty '
            'record — everything recorded before is in that file.',
      );
    }
  }

  @override
  Future<bool> save(Register register) async {
    try {
      await root.create(recursive: true);
      final tmp = File('${_recordFile.path}.tmp');
      await tmp.writeAsString(jsonEncode(register.toJson()), flush: true);
      await tmp.rename(_recordFile.path);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<bool> storeEvidenceFrom(String sourcePath, String fileName) async {
    try {
      await _evidence.create(recursive: true);
      await File(sourcePath).copy('${_evidence.path}/$fileName');
      return true;
    } on FileSystemException {
      return false;
    }
  }

  @override
  String? evidencePath(String fileName) {
    final f = File('${_evidence.path}/$fileName');
    return f.existsSync() ? f.path : null;
  }

  @override
  List<String> missingEvidence(Iterable<String> fileNames) => [
    for (final n in fileNames)
      if (evidencePath(n) == null) n,
  ];

  @override
  Future<String?> writeShareFile(String fileName, String content) async {
    try {
      await _outbox.create(recursive: true);
      final f = File('${_outbox.path}/$fileName');
      await f.writeAsString(content, flush: true);
      return f.path;
    } on FileSystemException {
      return null;
    }
  }
}

/// For a tablet that will not give the app a folder, and for tests. The app
/// still runs and still records, and the home screen says plainly that nothing
/// will be kept — it never pretends the record is safe.
class InMemoryRegisterRepository implements RegisterRepository {
  InMemoryRegisterRepository({this.pretendStorageFails = false});

  /// Lets a test drive the "this tablet refused to store it" path.
  final bool pretendStorageFails;

  Register? saved;
  final Set<String> storedEvidence = {};

  @override
  bool get isPersistent => false;

  @override
  String get locationDescription =>
      'Nowhere. This tablet gave the app no folder, so nothing is being kept.';

  @override
  (Register, String?) load() => (saved ?? Register.empty, null);

  @override
  Future<bool> save(Register register) async {
    if (pretendStorageFails) return false;
    saved = register;
    return true;
  }

  @override
  Future<bool> storeEvidenceFrom(String sourcePath, String fileName) async {
    if (pretendStorageFails) return false;
    storedEvidence.add(fileName);
    return true;
  }

  @override
  String? evidencePath(String fileName) =>
      storedEvidence.contains(fileName) ? 'memory:$fileName' : null;

  @override
  List<String> missingEvidence(Iterable<String> fileNames) => [
    for (final n in fileNames)
      if (!storedEvidence.contains(n)) n,
  ];

  @override
  Future<String?> writeShareFile(String fileName, String content) async =>
      pretendStorageFails ? null : 'memory:$fileName';
}
