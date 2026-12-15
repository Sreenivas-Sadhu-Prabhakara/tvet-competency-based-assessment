import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tvet_assessment_recorder/data/register_repository.dart';
import 'package:tvet_assessment_recorder/data/register_store.dart';
import 'package:tvet_assessment_recorder/domain/register.dart';
import 'package:tvet_assessment_recorder/main.dart';

import 'fixtures.dart';

/// Drives the real widget tree over a record held in memory: settings, a
/// checklist load, an assessment, ratings, evidence, the assessor's decision
/// and the Result Summary.
void main() {
  late FakeDevice device;
  late RegisterStore store;
  var at = DateTime.utc(2026, 12, 15, 9);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    at = DateTime.utc(2026, 12, 15, 9);
    device = FakeDevice(checklistJson: fixtureChecklistJson(units: 1));
    store = RegisterStore(
      InMemoryRegisterRepository(),
      device,
      clock: () => at = at.add(const Duration(seconds: 30)),
    );
    await tester.pumpWidget(AssessmentApp(store: store));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final f = find.text(text);
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  testWidgets('an empty record says what is missing, and claims nothing', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Competency assessment record'), findsOneWidget);
    expect(find.text('No assessor name set'), findsOneWidget);
    expect(find.text('No CBC checklist is loaded'), findsOneWidget);
    expect(find.text('Nothing is being kept'), findsOneWidget);
    expect(
      find.textContaining('it does not mean everybody passed'),
      findsOneWidget,
    );
    expect(find.textContaining('does not certify anybody'), findsOneWidget);
  });

  testWidgets('settings → checklist → assessment → ratings → evidence → '
      'decision → summary', (tester) async {
    await pumpApp(tester);

    // Nobody can record until there is a name against the lines.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'B. Reyes');
    await tester.pumpAndSettle();
    await tapText(tester, 'Save');
    expect(store.register.settings.assessorName, 'B. Reyes');
    expect(
      find.textContaining('Anyone who can unlock this tablet'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('No assessor name set'), findsNothing);

    // Load the centre's own checklist file.
    await tester.tap(find.byTooltip('CBC checklists'));
    await tester.pumpAndSettle();
    expect(find.text('This app ships no competency content'), findsOneWidget);
    await tapText(tester, 'Load a checklist file');
    expect(
      find.text(
        'FIXTURE-Q1 · Fixture Qualification One (not a real qualification)',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Fixture CBC (invented for tests)'),
      findsOneWidget,
    );
    expect(find.textContaining('B. Reyes at 2026-12-15'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Open an assessment.
    await tapText(tester, 'Start an assessment');
    await tester.enterText(find.byType(TextField).first, 'Fixture Candidate');
    await tester.pumpAndSettle();
    await tapText(tester, 'Open the assessment record');
    expect(find.text('Fixture Candidate'), findsWidgets);
    expect(find.text('Nothing recorded yet'), findsOneWidget);
    expect(find.text('No decision recorded'), findsOneWidget);
    expect(find.text('NO OVERALL RESULT RECORDED'), findsOneWidget);

    // The rating sheet.
    await tapText(tester, 'FX-U1 · Fixture unit 1');
    expect(find.text('Fixture criterion 1.1'), findsOneWidget);
    expect(find.text('Fixture criterion 1.2'), findsOneWidget);
    expect(
      find.textContaining(
        'Evidence required by the source document — NOT CAPTURED',
      ),
      findsOneWidget,
    );
    expect(find.text('No rating recorded.'), findsNWidgets(2));

    await tapText(tester, 'Observed / demonstrated');
    expect(find.text('Ratings incomplete'), findsWidgets);
    // Rate the second criterion too (the first chip is now taken).
    final chips = find.widgetWithText(ChoiceChip, 'Observed / demonstrated');
    await tester.ensureVisible(chips.at(1));
    await tester.tap(chips.at(1));
    await tester.pumpAndSettle();
    expect(store.register.standingOfType<RatingRecorded>().length, 2);
    expect(find.text('Evidence incomplete'), findsOneWidget);
    expect(find.text('Evidence required and not captured'), findsOneWidget);

    // Evidence, for the criterion the source document asks for it on.
    await tapText(tester, 'Photo for this criterion');
    final evidence = store.register.standingOfType<EvidenceCaptured>().single;
    expect(evidence.itemCode, 'FX-U1#1');
    expect(evidence.fileName.startsWith('ev-'), isTrue);
    expect(evidence.fileName.contains('Fixture'), isFalse);
    expect(find.text('Ready for the assessor’s decision'), findsOneWidget);

    // Until the assessor records one, there is no decision anywhere.
    expect(find.text('NO DECISION RECORDED'), findsOneWidget);
    expect(find.text('COMPETENT'), findsNothing);

    await tapText(tester, 'Record the assessor’s decision');
    expect(
      find.textContaining(
        'I, B. Reyes, record this as my own competency decision',
      ),
      findsOneWidget,
    );
    await tapText(tester, 'COMPETENT');
    final decision = store.register.standingOfType<DecisionRecorded>().single;
    expect(decision.decision, Decision.competent);
    expect(decision.assessorName, 'B. Reyes');
    expect(decision.unitCode, 'FX-U1');
    expect(find.text('Recorded by B. Reyes · ACC-FIXTURE'), findsNothing);
    expect(find.textContaining('Recorded by B. Reyes'), findsWidgets);

    // A second rating for the same criterion has to be declared a correction.
    await tapText(tester, 'Not observed');
    expect(find.text('Correct the rating on FX-U1#1'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'ticked the wrong line',
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Write the correction');
    expect(store.register.entries.whereType<RatingRecorded>().length, 3);
    expect(store.register.standingOfType<RatingRecorded>().length, 2);
    expect(find.textContaining('Corrects rat-'), findsOneWidget);

    // Back to the session, then the sheet.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 1 units decided'), findsOneWidget);
    await tapText(tester, 'Competency Assessment Result Summary');
    expect(find.text('This layout is not a TESDA form'), findsOneWidget);
    expect(
      find.textContaining('COMPETENCY ASSESSMENT RESULT SUMMARY'),
      findsOneWidget,
    );

    await tapText(tester, 'Record this copy and share it');
    expect(
      store.register.summaryCopies(store.register.sessions.single.sessionId),
      1,
    );
    expect(device.shared.length, 1);
  });

  testWidgets(
    'a checklist file that will not read stops the load and says so',
    (tester) async {
      await pumpApp(tester);
      await store.saveSettings(
        store.register.settings.copyWith(assessorName: 'B. Reyes'),
      );
      await tester.pumpAndSettle();
      device.checklistJson = '{"qualifications": [{"code": "X"}]}';

      await tester.tap(find.byTooltip('CBC checklists'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Load a checklist file');
      expect(find.textContaining('Nothing was loaded'), findsOneWidget);
      expect(store.register.library.isEmpty, isTrue);
      expect(find.textContaining('Nothing loaded.'), findsOneWidget);
    },
  );

  testWidgets('a decision cannot be recorded with no checklist loaded', (
    tester,
  ) async {
    await pumpApp(tester);
    await store.saveSettings(
      store.register.settings.copyWith(assessorName: 'B. Reyes'),
    );
    await tester.pumpAndSettle();
    // No checklist: the form refuses to open an assessment at all, because
    // there would be nothing to assess against.
    await tapText(tester, 'Start an assessment');
    expect(find.text('No checklist to assess against'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Fixture Candidate');
    await tester.pumpAndSettle();
    final button = find.widgetWithText(
      FilledButton,
      'Open the assessment record',
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });
}
