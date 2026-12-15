/// Two different kinds of time, kept apart on purpose.
///
/// A **recording time** is when this tool wrote a line. It comes from the
/// device clock, is a full UTC timestamp, and nobody may supply or change it.
///
/// An **asserted date** is a calendar day a person typed — the day they say the
/// assessment was carried out. It is a plain `YYYY-MM-DD` string so it never
/// shifts across a time zone, and it is never treated as proof of anything.
///
/// Mixing the two is how a record quietly becomes back-dated, so every entry in
/// `register.dart` carries both and every screen labels them separately.
library;

/// `2026-12-15` for a calendar day.
String isoDate(DateTime d) {
  final u = d.toUtc();
  return '${u.year.toString().padLeft(4, '0')}-'
      '${u.month.toString().padLeft(2, '0')}-'
      '${u.day.toString().padLeft(2, '0')}';
}

/// `2026-12-15T04:21:07Z` — a recording time, always UTC, always to the second.
String isoTimestamp(DateTime at) {
  final u = at.toUtc();
  return '${isoDate(u)}T'
      '${u.hour.toString().padLeft(2, '0')}:'
      '${u.minute.toString().padLeft(2, '0')}:'
      '${u.second.toString().padLeft(2, '0')}Z';
}

bool isIsoDate(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return false;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return false;
  final dt = DateTime.utc(y, mo, d);
  return dt.year == y && dt.month == mo && dt.day == d;
}

/// A recording timestamp this tool itself wrote. Anything else is refused by
/// [Register.add] rather than stored and believed.
bool isIsoTimestamp(String s) {
  final m = RegExp(
    r'^(\d{4}-\d{2}-\d{2})T(\d{2}):(\d{2}):(\d{2})Z$',
  ).firstMatch(s);
  if (m == null) return false;
  if (!isIsoDate(m.group(1)!)) return false;
  final h = int.parse(m.group(2)!);
  final mi = int.parse(m.group(3)!);
  final se = int.parse(m.group(4)!);
  return h < 24 && mi < 60 && se < 60;
}

/// The calendar day of a recording timestamp, for showing beside an asserted
/// date so a reader can see when the two disagree.
String dayOfTimestamp(String ts) => ts.substring(0, 10);

/// `2026-12-15 04:21 UTC`, for the screen. The zone is always shown: a record
/// that decides someone's certification should never hide which clock it used.
String readableTimestamp(String ts) => isIsoTimestamp(ts)
    ? '${ts.substring(0, 10)} ${ts.substring(11, 16)} UTC'
    : ts;
