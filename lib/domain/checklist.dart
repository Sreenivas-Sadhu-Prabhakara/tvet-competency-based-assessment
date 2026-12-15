/// The CBC checklist the assessment centre loads, and nothing else.
///
/// **This tool ships no competency content.** Competency-Based Curricula and
/// Training Regulations are published TESDA documents; their units, elements
/// and performance criteria are not reproduced here from memory, because a
/// checklist that looked official and was wrong would fabricate the basis of
/// somebody's certification. The centre loads its own file, transcribed from
/// the document it holds, and every qualification carries the stamp of the
/// source and version that was loaded ([ChecklistSource]). That stamp is shown
/// on screen and printed on the Result Summary.
///
/// A unit with no checklist loaded is reported as *no checklist loaded*. It is
/// never reported as a pass, and the assessor cannot record a decision against
/// a unit this file does not contain.
///
/// File format (see `checklists/template.json` and the README):
/// ```json
/// {
///   "formatVersion": 1,
///   "qualifications": [
///     {
///       "code": "<qualification code as printed in the TR>",
///       "title": "<qualification title>",
///       "trainingRegulations": "<the TR document and edition you hold>",
///       "source": {
///         "documentTitle": "<the CBC document you transcribed>",
///         "publisher": "<who published it>",
///         "version": "<edition / version as printed on it>",
///         "reference": "<page, section or file reference>"
///       },
///       "units": [
///         {
///           "code": "<unit of competency code>",
///           "title": "<unit title>",
///           "items": [
///             {
///               "text": "<performance criterion, as printed>",
///               "method": "<evidence-gathering method named in the document>",
///               "evidenceRequired": true
///             }
///           ]
///         }
///       ]
///     }
///   ]
/// }
/// ```
library;

/// Thrown when a loaded file is not what it claims to be. It names the JSON
/// path that failed so the centre can fix that line, instead of ending up with
/// a half-read checklist that looks complete.
class ChecklistFormatException implements Exception {
  const ChecklistFormatException(this.path, this.message);

  /// e.g. `qualifications[2].units[0].items[5].text`
  final String path;
  final String message;

  @override
  String toString() => 'Checklist file problem at $path: $message';
}

/// Where a loaded checklist came from, as the centre stated it. Required: a
/// checklist with no stated source is refused, not loaded as anonymous.
class ChecklistSource {
  const ChecklistSource({
    required this.documentTitle,
    required this.publisher,
    required this.version,
    required this.reference,
    required this.loadedBy,
    required this.loadedAt,
  });

  /// The document the centre transcribed, e.g. the CBC for the qualification.
  final String documentTitle;

  /// Who published it, as read off the document.
  final String publisher;

  /// Edition / version / date as printed on the document.
  final String version;

  /// Page, section or file reference inside that document.
  final String reference;

  /// The person at the centre who loaded the file.
  final String loadedBy;

  /// This tool's recording time for the load. Never supplied by the file.
  final String loadedAt;

  String get oneLine =>
      '$documentTitle — $publisher, $version'
      '${reference.isEmpty ? '' : ' ($reference)'}';

  Map<String, Object?> toJson() => {
    'documentTitle': documentTitle,
    'publisher': publisher,
    'version': version,
    'reference': reference,
    'loadedBy': loadedBy,
    'loadedAt': loadedAt,
  };

  factory ChecklistSource.fromJson(Map<String, Object?> j) => ChecklistSource(
    documentTitle: _str(j, 'documentTitle', 'source'),
    publisher: _str(j, 'publisher', 'source'),
    version: _str(j, 'version', 'source'),
    reference: _optStr(j['reference']),
    loadedBy: _optStr(j['loadedBy']),
    loadedAt: _optStr(j['loadedAt']),
  );
}

/// One line of a rating sheet: a performance criterion the assessor observes.
class ChecklistItem {
  const ChecklistItem({
    required this.code,
    required this.text,
    this.method = '',
    this.evidenceRequired = false,
  });

  /// Stable within its unit; generated as `<unitCode>#<n>` when the file does
  /// not give one, so ratings survive a reload of the same document.
  final String code;

  /// The criterion exactly as the centre transcribed it.
  final String text;

  /// The evidence-gathering method the source document names for this line
  /// (free text — this tool does not supply a list of methods).
  final String method;

  /// True when the source document requires captured evidence for this line.
  final bool evidenceRequired;

  Map<String, Object?> toJson() => {
    'code': code,
    'text': text,
    'method': method,
    'evidenceRequired': evidenceRequired,
  };
}

class CompetencyUnit {
  const CompetencyUnit({
    required this.code,
    required this.title,
    required this.items,
  });

  final String code;
  final String title;
  final List<ChecklistItem> items;

  ChecklistItem? itemByCode(String code) {
    for (final i in items) {
      if (i.code == code) return i;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'title': title,
    'items': [for (final i in items) i.toJson()],
  };
}

class Qualification {
  const Qualification({
    required this.code,
    required this.title,
    required this.trainingRegulations,
    required this.source,
    required this.units,
  });

  final String code;
  final String title;

  /// The Training Regulations document and edition the centre holds, as typed.
  /// Programme registration against those TR is a different job, done by the
  /// sibling tool named in the README; this tool only records what was stated.
  final String trainingRegulations;

  final ChecklistSource source;
  final List<CompetencyUnit> units;

  CompetencyUnit? unitByCode(String code) {
    for (final u in units) {
      if (u.code == code) return u;
    }
    return null;
  }

  int get itemCount => units.fold(0, (n, u) => n + u.items.length);

  Map<String, Object?> toJson() => {
    'code': code,
    'title': title,
    'trainingRegulations': trainingRegulations,
    'source': source.toJson(),
    'units': [for (final u in units) u.toJson()],
  };

  factory Qualification.fromJson(Map<String, Object?> j) => Qualification(
    code: _optStr(j['code']),
    title: _optStr(j['title']),
    trainingRegulations: _optStr(j['trainingRegulations']),
    source: ChecklistSource.fromJson(_map(j['source'], 'source')),
    units: [
      for (final u in _list(j['units'], 'units'))
        CompetencyUnit(
          code: _optStr(_map(u, 'units[]')['code']),
          title: _optStr(_map(u, 'units[]')['title']),
          items: [
            for (final i in _list(_map(u, 'units[]')['items'], 'units[].items'))
              ChecklistItem(
                code: _optStr(_map(i, 'items[]')['code']),
                text: _optStr(_map(i, 'items[]')['text']),
                method: _optStr(_map(i, 'items[]')['method']),
                evidenceRequired:
                    _map(i, 'items[]')['evidenceRequired'] == true,
              ),
          ],
        ),
    ],
  );
}

/// Every qualification the centre has loaded. Empty until somebody loads a
/// file — which is the correct state, not a fault to paper over.
class ChecklistLibrary {
  const ChecklistLibrary(this.qualifications);

  static const ChecklistLibrary empty = ChecklistLibrary(<Qualification>[]);

  final List<Qualification> qualifications;

  bool get isEmpty => qualifications.isEmpty;

  /// Null when this tool has no checklist for [code]. Callers say
  /// "not in this tool's data" — never "nothing required".
  Qualification? byCode(String code) {
    for (final q in qualifications) {
      if (q.code == code) return q;
    }
    return null;
  }

  /// Replaces the qualification with the same code, or adds it. Loading a newer
  /// edition of one qualification never silently drops the others.
  ChecklistLibrary withQualification(Qualification q) => ChecklistLibrary([
    for (final existing in qualifications)
      if (existing.code != q.code) existing,
    q,
  ]);

  Map<String, Object?> toJson() => {
    'qualifications': [for (final q in qualifications) q.toJson()],
  };

  factory ChecklistLibrary.fromJson(Map<String, Object?> j) =>
      ChecklistLibrary([
        for (final q in _list(j['qualifications'], 'qualifications'))
          Qualification.fromJson(_map(q, 'qualifications[]')),
      ]);
}

/// Reads a checklist file the centre supplies.
///
/// Throws [ChecklistFormatException] on anything it cannot read, naming the
/// path. Nothing is accepted partially: either the whole file parses or the
/// load is refused, because a checklist missing half its criteria would read on
/// screen as a candidate who has been fully assessed.
///
/// [loadedBy] and [loadedAt] are stamped on by this tool. A `loadedBy` or
/// `loadedAt` inside the file is ignored: the record of who loaded a document,
/// and when, belongs to the tool, not to the document.
List<Qualification> parseChecklistFile(
  Object? decoded, {
  required String loadedBy,
  required String loadedAt,
}) {
  if (loadedBy.trim().isEmpty) {
    throw const ChecklistFormatException(
      'loadedBy',
      'name the person loading this file before loading it',
    );
  }
  final root = _map(decoded, 'file');
  final version = root['formatVersion'];
  if (version != null && version != 1) {
    throw ChecklistFormatException(
      'formatVersion',
      'this app reads format version 1, the file says $version',
    );
  }
  final raw = _list(root['qualifications'], 'qualifications');
  if (raw.isEmpty) {
    throw const ChecklistFormatException(
      'qualifications',
      'the file holds no qualifications',
    );
  }

  final out = <Qualification>[];
  final seenCodes = <String>{};
  for (var qi = 0; qi < raw.length; qi++) {
    final path = 'qualifications[$qi]';
    final q = _map(raw[qi], path);
    final code = _str(q, 'code', path);
    final title = _str(q, 'title', path);
    final tr = _str(q, 'trainingRegulations', path);
    if (!seenCodes.add(code)) {
      throw ChecklistFormatException(
        '$path.code',
        'the code "$code" appears twice in this file',
      );
    }

    final srcPath = '$path.source';
    final src = _map(q['source'], srcPath);
    final source = ChecklistSource(
      documentTitle: _str(src, 'documentTitle', srcPath),
      publisher: _str(src, 'publisher', srcPath),
      version: _str(src, 'version', srcPath),
      reference: _optStr(src['reference']),
      loadedBy: loadedBy.trim(),
      loadedAt: loadedAt,
    );

    final unitsRaw = _list(q['units'], '$path.units');
    if (unitsRaw.isEmpty) {
      throw ChecklistFormatException(
        '$path.units',
        'a qualification with no units of competency cannot be assessed '
            'against',
      );
    }
    final units = <CompetencyUnit>[];
    final seenUnits = <String>{};
    for (var ui = 0; ui < unitsRaw.length; ui++) {
      final uPath = '$path.units[$ui]';
      final u = _map(unitsRaw[ui], uPath);
      final uCode = _str(u, 'code', uPath);
      if (!seenUnits.add(uCode)) {
        throw ChecklistFormatException(
          '$uPath.code',
          'the unit code "$uCode" appears twice in this qualification',
        );
      }
      final itemsRaw = _list(u['items'], '$uPath.items');
      if (itemsRaw.isEmpty) {
        throw ChecklistFormatException(
          '$uPath.items',
          'a unit with no criteria would show as fully rated the moment it was '
              'opened',
        );
      }
      final items = <ChecklistItem>[];
      final seenItems = <String>{};
      for (var ii = 0; ii < itemsRaw.length; ii++) {
        final iPath = '$uPath.items[$ii]';
        final i = _map(itemsRaw[ii], iPath);
        final given = _optStr(i['code']);
        final itemCode = given.isEmpty ? '$uCode#${ii + 1}' : given;
        if (!seenItems.add(itemCode)) {
          throw ChecklistFormatException(
            '$iPath.code',
            'the criterion code "$itemCode" appears twice in this unit',
          );
        }
        final ev = i['evidenceRequired'];
        if (ev != null && ev is! bool) {
          throw ChecklistFormatException(
            '$iPath.evidenceRequired',
            'expected true or false, found ${ev.runtimeType}',
          );
        }
        items.add(
          ChecklistItem(
            code: itemCode,
            text: _str(i, 'text', iPath),
            method: _optStr(i['method']),
            evidenceRequired: ev == true,
          ),
        );
      }
      units.add(
        CompetencyUnit(
          code: uCode,
          title: _str(u, 'title', uPath),
          items: items,
        ),
      );
    }

    out.add(
      Qualification(
        code: code,
        title: title,
        trainingRegulations: tr,
        source: source,
        units: units,
      ),
    );
  }
  return out;
}

Map<String, Object?> _map(Object? v, String path) {
  if (v is Map<String, Object?>) return v;
  if (v is Map) return v.map((k, value) => MapEntry('$k', value));
  throw ChecklistFormatException(
    path,
    v == null ? 'missing' : 'expected an object, found ${v.runtimeType}',
  );
}

List<Object?> _list(Object? v, String path) {
  if (v is List) return v;
  throw ChecklistFormatException(
    path,
    v == null ? 'missing' : 'expected a list, found ${v.runtimeType}',
  );
}

String _str(Map<String, Object?> j, String key, String path) {
  final v = j[key];
  if (v is String && v.trim().isNotEmpty) return v.trim();
  throw ChecklistFormatException(
    '$path.$key',
    v == null || (v is String && v.trim().isEmpty)
        ? 'missing or blank'
        : 'expected text, found ${v.runtimeType}',
  );
}

String _optStr(Object? v) => v is String ? v.trim() : '';
