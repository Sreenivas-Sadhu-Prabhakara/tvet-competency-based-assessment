import 'package:flutter/material.dart';

import '../domain/assessment.dart';
import '../domain/checklist.dart';
import '../domain/dates.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';

/// The rating sheet for one unit of competency: every criterion from the
/// loaded checklist, the assessor's rating against each, the evidence held,
/// and the assessor's own decision.
class UnitScreen extends StatelessWidget {
  const UnitScreen({
    required this.sessionId,
    required this.unitCode,
    super.key,
  });

  final String sessionId;
  final String unitCode;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final progress = assessSession(store.register, sessionId);
    final unit = progress?.qualification?.unitByCode(unitCode);
    final up = progress?.units.where((u) => u.unitCode == unitCode).firstOrNull;

    if (progress == null || unit == null || up == null) {
      return Scaffold(
        appBar: AppBar(title: Text(unitCode)),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: LoudBanner(
            title: 'No checklist loaded for this unit',
            text:
                'This tool holds no criteria for this unit, so there is '
                'nothing to rate against and nothing to show. That is an '
                'absence of data, not an assessment with nothing outstanding.',
          ),
        ),
      );
    }

    final evidence = progress.evidence
        .where((e) => e.unitCode == unitCode)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text('$unitCode · ${unit.title}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StateChip(up.state),
          const SizedBox(height: 10),
          if (up.unratedItemCodes.isNotEmpty)
            LoudBanner(
              title: 'Ratings incomplete',
              text:
                  '${up.unratedItemCodes.length} of ${up.itemsTotal} criteria '
                  'have no rating recorded. An unrated criterion is not a '
                  'passed one.',
              severity: BannerSeverity.caution,
            ),
          if (up.itemsAwaitingEvidence.isNotEmpty)
            LoudBanner(
              title: 'Evidence required and not captured',
              text:
                  'The source document marks evidence as required for: '
                  '${up.itemsAwaitingEvidence.join(', ')}.',
              severity: BannerSeverity.caution,
            ),
          if (up.evidenceShortOfPolicy)
            LoudBanner(
              title: 'Below this centre’s evidence policy',
              text:
                  '${up.evidenceCount} evidence item(s) captured; this centre '
                  'asks for ${up.minEvidencePerUnit} per unit. That figure is '
                  'the centre’s own setting, not a TESDA requirement.',
              severity: BannerSeverity.caution,
            ),

          Text(
            'Performance criteria',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            'As transcribed by the centre from '
            '${progress.qualification!.source.oneLine}.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          for (final item in unit.items)
            _CriterionCard(
              sessionId: sessionId,
              unitCode: unitCode,
              item: item,
              rating: up.ratings[item.code],
              hasEvidence: evidence.any((e) => e.itemCode == item.code),
            ),

          const SizedBox(height: 16),
          SectionCard(
            title: 'Evidence held on this tablet',
            children: [
              Text(
                'Photos and video of a candidate are personal data. They are '
                'copied into this app’s private folder and never leave '
                'the tablet; file names carry no candidate name, reference or '
                'date.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              if (evidence.isEmpty)
                const Text('Nothing captured for this unit.'),
              for (final e in evidence)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    e.kind == EvidenceKind.photo
                        ? Icons.photo_camera_outlined
                        : Icons.videocam_outlined,
                  ),
                  title: Text(e.fileName),
                  subtitle: Text(
                    '${e.itemCode.isEmpty ? 'whole unit' : e.itemCode}'
                    '${e.caption.isEmpty ? '' : ' · ${e.caption}'}\n'
                    '${readableTimestamp(e.recordedAt)} · ${e.recordedBy}',
                  ),
                  isThreeLine: true,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: store.canRecord
                          ? () => _capture(
                              context,
                              sessionId,
                              unitCode,
                              EvidenceKind.photo,
                            )
                          : null,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Photo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: store.canRecord
                          ? () => _capture(
                              context,
                              sessionId,
                              unitCode,
                              EvidenceKind.video,
                            )
                          : null,
                      icon: const Icon(Icons.videocam_outlined),
                      label: const Text('Video'),
                    ),
                  ),
                ],
              ),
            ],
          ),

          SectionCard(
            title: 'Assessor’s decision on this unit',
            children: [
              Text(
                'This app does not decide. It shows what is recorded and what '
                'is missing; the judgement is the accredited assessor’s '
                'and is recorded in their name.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              if (up.decision != null) ...[
                DecisionChip(up.decision!, overGaps: up.decisionOverGaps),
                if (up.decision!.basis.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  FieldRow('Basis stated by the assessor', up.decision!.basis),
                ],
                const SizedBox(height: 8),
                Text(
                  'Recorded at ${readableTimestamp(up.decision!.recordedAt)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => recordDecisionDialog(
                    context,
                    sessionId: sessionId,
                    unitCode: unitCode,
                    what: 'the decision on $unitCode',
                    correctsId: up.decision!.id,
                  ),
                  child: const Text('Correct the recorded decision'),
                ),
              ] else ...[
                const Text('NO DECISION RECORDED'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: store.canRecord
                      ? () => recordDecisionDialog(
                          context,
                          sessionId: sessionId,
                          unitCode: unitCode,
                          what: 'the decision on $unitCode',
                        )
                      : null,
                  child: const Text('Record the assessor’s decision'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _capture(
  BuildContext context,
  String sessionId,
  String unitCode,
  EvidenceKind kind, {
  String itemCode = '',
}) async {
  final store = RegisterScope.read(context);
  final error = await store.captureEvidence(
    sessionId: sessionId,
    unitCode: unitCode,
    itemCode: itemCode,
    kind: kind,
  );
  if (!context.mounted) return;
  if (error != null) {
    showProblem(context, error);
  }
}

/// One criterion: its text, the method the source document names, the rating
/// recorded against it and who recorded it.
class _CriterionCard extends StatelessWidget {
  const _CriterionCard({
    required this.sessionId,
    required this.unitCode,
    required this.item,
    required this.rating,
    required this.hasEvidence,
  });

  final String sessionId;
  final String unitCode;
  final ChecklistItem item;
  final RatingRecorded? rating;
  final bool hasEvidence;

  Future<void> _rate(BuildContext context, Rating value) async {
    final store = RegisterScope.read(context);
    var correctsId = '';
    var reason = '';
    if (rating != null) {
      if (rating!.rating == value) return;
      final given = await askCorrectionReason(
        context,
        'the rating on ${item.code}',
      );
      if (given == null) return;
      correctsId = rating!.id;
      reason = given;
    }
    final error = await store.recordRating(
      sessionId: sessionId,
      unitCode: unitCode,
      itemCode: item.code,
      rating: value,
      correctsId: correctsId,
      reason: reason,
    );
    if (!context.mounted) return;
    if (error != null) showProblem(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final theme = Theme.of(context);
    final current = rating;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.code, style: theme.textTheme.bodySmall),
            Text(item.text, style: theme.textTheme.bodyLarge),
            if (item.method.isNotEmpty)
              Text(
                'Method named in the source document: ${item.method}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (item.evidenceRequired)
              Text(
                hasEvidence
                    ? 'Evidence required — captured.'
                    : 'Evidence required by the source document — NOT CAPTURED.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in Rating.values)
                  ChoiceChip(
                    label: Text(r.label),
                    selected: current?.rating == r,
                    onSelected: store.canRecord
                        ? (_) => _rate(context, r)
                        : null,
                  ),
              ],
            ),
            if (current == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No rating recorded.',
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${current.rating.label} — recorded by '
                      '${current.recordedBy} at '
                      '${readableTimestamp(current.recordedAt)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (current.isCorrection)
                      Text(
                        'Corrects ${current.supersedesId}: '
                        '${current.supersedeReason}',
                        style: theme.textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: store.canRecord
                    ? () => _capture(
                        context,
                        sessionId,
                        unitCode,
                        EvidenceKind.photo,
                        itemCode: item.code,
                      )
                    : null,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Photo for this criterion'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Records a competency decision as the assessor's own.
///
/// There is no default: the assessor presses COMPETENT or NOT YET COMPETENT,
/// and the dialog names them in the first person before it writes anything.
Future<void> recordDecisionDialog(
  BuildContext context, {
  required String sessionId,
  required String unitCode,
  required String what,
  String correctsId = '',
}) async {
  final store = RegisterScope.read(context);
  final progress = assessSession(store.register, sessionId);
  if (progress == null) {
    showProblem(context, 'That assessment is not in the record.');
    return;
  }

  final taken = await showDialog<_RecordedDecision>(
    context: context,
    builder: (context) => _DecisionDialog(
      what: what,
      unitCode: unitCode,
      correcting: correctsId.isNotEmpty,
      progress: progress,
      fallbackAssessor: store.register.settings.assessorName,
      fallbackAccreditation: store.register.settings.assessorAccreditation,
    ),
  );
  if (taken == null) return;

  final error = await store.recordDecision(
    sessionId: sessionId,
    unitCode: unitCode,
    decision: taken.decision,
    assessorName: taken.assessorName,
    assessorAccreditation: taken.accreditation,
    basis: taken.basis,
    correctsId: correctsId,
    reason: taken.reason,
  );
  if (!context.mounted) return;
  if (error != null) showProblem(context, error);
}

/// What the assessor pressed, and what they typed with it.
class _RecordedDecision {
  const _RecordedDecision({
    required this.decision,
    required this.assessorName,
    required this.accreditation,
    required this.basis,
    required this.reason,
  });

  final Decision decision;
  final String assessorName;
  final String accreditation;
  final String basis;
  final String reason;
}

class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({
    required this.what,
    required this.unitCode,
    required this.correcting,
    required this.progress,
    required this.fallbackAssessor,
    required this.fallbackAccreditation,
  });

  final String what;
  final String unitCode;
  final bool correcting;
  final SessionProgress progress;
  final String fallbackAssessor;
  final String fallbackAccreditation;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.progress.session.assessorName.isEmpty
        ? widget.fallbackAssessor
        : widget.progress.session.assessorName,
  );
  late final TextEditingController _accreditation = TextEditingController(
    text: widget.progress.session.assessorAccreditation.isEmpty
        ? widget.fallbackAccreditation
        : widget.progress.session.assessorAccreditation,
  );
  final _basis = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _accreditation.dispose();
    _basis.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// What is still outstanding on the record. Shown before the assessor
  /// decides, so a decision is never taken over a gap nobody mentioned.
  List<String> get _gaps => [
    if (widget.unitCode.isEmpty)
      for (final u in widget.progress.unitsWithoutDecision)
        '${u.unitCode}: no decision recorded',
    for (final u in widget.progress.units)
      if (widget.unitCode.isEmpty || u.unitCode == widget.unitCode)
        if (u.state.hasGap) '${u.unitCode}: ${u.state.label.toLowerCase()}',
  ];

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      (!widget.correcting || _reason.text.trim().isNotEmpty);

  void _take(Decision decision) => Navigator.pop(
    context,
    _RecordedDecision(
      decision: decision,
      assessorName: _name.text,
      accreditation: _accreditation.text,
      basis: _basis.text,
      reason: _reason.text,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final gaps = _gaps;
    return AlertDialog(
      title: Text('Record ${widget.what}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (gaps.isNotEmpty) ...[
              const Text(
                'Still outstanding on the record:',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final g in gaps) Text('\u2022 $g'),
              const SizedBox(height: 8),
              const Text(
                'You may still record a decision. It will be marked in the '
                'record and on the Result Summary as recorded over an '
                'incomplete record.',
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Accredited assessor making this decision',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _accreditation,
              decoration: const InputDecoration(
                labelText: 'Accreditation number as stated',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _basis,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'What the decision rests on, in your words',
              ),
            ),
            if (widget.correcting) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _reason,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Why the earlier decision is being corrected',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              _name.text.trim().isEmpty
                  ? 'Enter the assessor\u2019s name: a competency decision is '
                        'recorded in the name of the person who made it.'
                  : 'Recorded as: \u201cI, ${_name.text.trim()}, record this as '
                        'my own competency decision.\u201d The app has not '
                        'worked anything out.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: _ready ? () => _take(Decision.notYetCompetent) : null,
          child: const Text('NOT YET COMPETENT'),
        ),
        FilledButton(
          onPressed: _ready ? () => _take(Decision.competent) : null,
          child: const Text('COMPETENT'),
        ),
      ],
    );
  }
}
