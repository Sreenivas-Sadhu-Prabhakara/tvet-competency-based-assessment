# TVET Competency-Based Assessment Recorder

An offline Android tablet app for **TESDA assessment centres and accredited competency
assessors**. It loads the centre's own **CBC checklist** for a qualification, records a rating
against every performance criterion, captures photo and video evidence inline, and produces a
Competency Assessment Result Summary — in place of the rating sheets and observation checklists
that go home in a folder and get lost.

Two things it will not do, because this record decides whether a person may work in their trade:

- **It never decides.** The competency decision is the accredited assessor's. The app has no
  function anywhere that turns ratings into an outcome; a decision only exists in the record
  once an assessor has pressed it and it carries their name.
- **It ships no competency content.** CBC and Training Regulations are published TESDA
  documents. Nothing in this repository reproduces their units, elements or criteria, and
  nothing was written from memory. The centre loads its own file, and every qualification keeps
  the stamp of the source and version that was loaded.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) · explainer site:
<https://sreenivas-sadhu-prabhakara.github.io/tvet-competency-based-assessment/>

Programme registration against Training Regulations — the centre's own UTPRAS side of this work
— is a different job, done by a sibling tool:
[`tesda-utpras-program-registration`](https://github.com/Sreenivas-Sadhu-Prabhakara/tesda-utpras-program-registration).
This tool records what happened when a candidate was assessed; that one registers the programme.

## What it does

- **Loads the centre's CBC checklist** from a JSON file the centre transcribes from the document
  it holds (`checklists/template.json` has the format). Every qualification carries
  `documentTitle`, `publisher`, `version` and a reference, plus who loaded it and when — stamped
  by the app, never taken from the file. That stamp is on screen and on every Result Summary.
  One bad line and **nothing** loads; the app names the JSON path that failed.
- **Records a rating per criterion** — *Observed / demonstrated*, *Not observed* or *Not
  applicable*. No scores: a competency assessment is a judgement against criteria, and a number
  would invite the tool to add them up.
- **Captures photo and video evidence** with the tablet's own camera, against a unit or against
  one criterion. Files are copied into the app's private folder; if the tablet will not store
  the file, **no evidence line is written at all**.
- **Shows what is still missing**, per unit: *no checklist loaded*, *nothing recorded yet*,
  *ratings incomplete*, *evidence incomplete*, or *ready for the assessor's decision* — which is
  a statement about the paperwork, not about the candidate.
- **Records the assessor's decision**, per unit and overall, in their name, with the basis in
  their words. A decision taken while the record still had gaps is marked as such, in the record
  and on the sheet.
- **Produces the Competency Assessment Result Summary** (see the layout notice below), listing
  every unit, what was rated, what was missing, and whose decision each one is. A unit with no
  decision reads `NO DECISION RECORDED`; a session with no overall result reads `NO OVERALL
  RESULT RECORDED`. Nothing is left blank for a reader to fill in with an assumption.
- **Exports the whole register as CSV** — the only backup there is.

### Append-only, like the paper it replaces

- No edit path and no delete path, not even a private one.
- No back-dating: every line carries the app's own clock reading, and a line timed before the
  previous one is refused outright (fix the tablet clock, not the record).
- A **correction is a new line** that names the line it replaces and says why. The original
  stays in the register, stays readable, and is struck through in the audit trail. A line can be
  corrected once, so the chain never forks.
- Totals are never stored. What a unit's state is, and what is still missing, is worked out by
  replaying the entries every time.
- The **assessment date the centre types** and the **time the app recorded a line** are separate,
  separately-labelled fields, and the app says so when they disagree.

> **Layout notice.** The Competency Assessment Result Summary this app produces is **this app's
> own working layout, not a TESDA form**, and it is not a transcription of one. It is a
> plain-text working sheet so a centre can read back everything it recorded. **Check it against
> TESDA's current prescribed Competency Assessment Result Summary before submitting anything.**
> The notice is printed on the sheet itself, top and bottom, and shown on the screen that
> produces it. The layout lives in exactly one file, `lib/domain/result_summary.dart`, and a
> test fails the build if it is duplicated anywhere else.

## Who it's for

TESDA-accredited assessment centres and accredited competency assessors in the Philippines who
assess candidates against a CBC and currently capture rating sheets, observation checklists and
portfolio photographs on paper. Built for one tablet at a workshop bench: large type, large tap
targets, no account, no setup beyond the centre's own checklist file.

## The named rules it works with

| Rule / document | What the app does with it | What is left to you |
| --- | --- | --- |
| **TESDA competency-based assessment** | Records evidence and the accredited assessor's own competency decision against the criteria the centre loaded. It is not a submission and certifies nobody | Carrying out the assessment, the judgement itself, and everything TESDA requires afterwards |
| **Competency-Based Curriculum (CBC)** for a qualification | Loads units of competency and performance criteria **from the centre's own transcription**, stamped with the document, publisher, version and reference the centre entered, shown in the UI and printed on the sheet | Transcribing the document correctly and keeping it current. The app ships no CBC content and validates none of it |
| **Training Regulations (TR)** | Recorded per qualification as the centre stated it, and printed on the sheet | Holding the current TR; **programme registration against them is the sibling tool's job, not this one's** |
| Competency Assessment Result Summary | Produces a working sheet with every unit, rating, gap and recorded decision — **this app's own layout** (see the notice above) | Checking it against TESDA's current prescribed form before submitting anything |
| Assessor and centre accreditation | Recorded **as stated**, printed with "not verified by this app" beside it | Being accredited, and proving it |

No circular numbers, form numbers, fees or validity periods are built in, because none could be
stated with confidence. The only numeric setting in the app — how many pieces of evidence a unit
needs — is labelled in the UI, in the sheet and here as **the centre's own policy, not a TESDA
requirement**.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected Android tablet or emulator

flutter test                # checklist loader, register rules, readiness engine, sheet, UI
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release
```

Layout:

```
lib/domain/   pure Dart, no Flutter imports (a test enforces it)
  dates.dart           recording timestamps vs asserted dates, kept apart
  checklist.dart       the CBC file format, its loader, and the source stamp
  register.dart        append-only entries, corrections, the amendment chain
  assessment.dart      the readiness engine — gaps, never a verdict
  result_summary.dart  the Result Summary layout (the ONLY copy of it)
  export.dart          CSV of the whole register
lib/data/     one JSON file + an evidence/ folder in the app's private dir
lib/ui/       screens
test/         the rules, one file per concern, plus a widget test of the flow
checklists/   template.json — empty on purpose; the format, documented
docs/         explainer site (GitHub Pages)
```

Runtime dependencies, each doing something the app cannot do itself: `file_selector` (open the
centre's checklist file), `image_picker` (camera), `path_provider` (the app's private folder),
`share_plus` (hand the sheet to the centre's own printer or mail app). **No fonts are bundled or
fetched** — the app uses the platform's own type, so it works with no network and honours the
text size the user has set.

## The checklist file

`checklists/template.json` is empty and documented. Fill it in from the CBC your centre holds,
then load it in the app under **CBC checklists → Load a checklist file**. The loader refuses, by
JSON path, a qualification with no source block, no Training Regulations, no units; a unit with
no criteria; a criterion with no text; duplicate codes; an `evidenceRequired` that is not
true/false; and a format version it does not read. Loading the template as shipped is refused
with *"the file holds no qualifications"* — an empty file never pretends to be a loaded one.

## Who can read the data, and where it is

The record lives in **one JSON file and one `evidence/` folder in the app's private directory on
the tablet** (`Settings → Where the record is kept` shows the exact path). It holds candidates'
names, their ratings, and **photographs and video of real people — personal data**.

- **Anyone who can unlock the tablet and open the app can read all of it.** The app has no
  password of its own: the device lock and the centre's custody of the tablet are the only
  protection.
- On Android another app cannot read this app's private folder, but **anyone with physical
  access, a device backup, or a factory-restore can**.
- **Nothing is ever uploaded.** There is no network code in the app and the released Android
  build declares **no INTERNET permission** — a test fails the build if an HTTP client, a socket
  or a web import appears anywhere in `lib/`.
- Evidence file names are built from an opaque entry id only (`ev-ev-m9x1-4.jpg`): **no candidate
  name, reference, qualification or date appears in any file name**, so a directory listing, a
  backup index or a share dialog leaks nothing about who is in the picture.
- The Result Summary is shared as text and a `.txt` file through the tablet's own share sheet;
  **evidence files are never attached**. The CSV export names candidates and is personal data
  too — keep it where the centre controls it.
- If the tablet is lost, the record is gone. Export the CSV regularly. A stored file that cannot
  be read is **moved aside, never overwritten**, and the app says so on the home screen.

## Scope and accuracy — what it does NOT do

- **It does not decide, and it does not certify.** No ratings-to-outcome function exists; a test
  fails the build if `assessment.dart` ever names a decision value. Certification is TESDA's,
  and a signature on this sheet is not a submission to anybody.
- **It ships no CBC, TR or competency content** and verifies none of what is loaded. If the
  centre transcribes a criterion wrongly, the app will show it wrongly.
- **The Result Summary layout is this app's own**, not TESDA's prescribed form. Check it before
  filing. The layout is in one file so there is one place to change it.
- **No cloud, no sync, no backup, no multi-device.** One tablet, one record. Two tablets cannot
  be reconciled.
- **No verification of anything stated** — assessor accreditation, centre accreditation, TR
  edition and candidate references are recorded as typed, and printed as stated.
- **No scheduling, no fees, no candidate registration, no programme registration.**
- **Corrections only, never edits.** A wrong line stays in the record with the correction beside
  it. There is no way to remove anything, including evidence, which is the point.
- **Evidence is not proof of itself.** The app does not timestamp, watermark, hash or sign the
  files and does not claim to be tamper-evident; it records which file was captured when, by
  whom, against which criterion.
- **No audio, no signatures on screen, no printing.** Sheets go out through the share sheet.
- **Android only** (iOS was not built or tested), **English only**, one assessor name per tablet.
- Calls made while building, flagged here rather than hidden: the default evidence policy of one
  item per unit is a starting value and not a rule; evidence-gathering methods are free text from
  the loaded file because this app does not supply a list of methods; and a decision recorded
  over an incomplete record is allowed, because the assessor judges — it is marked, not blocked.

MIT licensed.
