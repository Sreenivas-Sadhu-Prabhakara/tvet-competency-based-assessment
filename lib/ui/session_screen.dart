import 'package:flutter/material.dart';

import '../domain/assessment.dart';
import '../domain/dates.dart';
import '../domain/register.dart';
import '../domain/result_summary.dart';
import 'app_scope.dart';
import 'common.dart';
import 'summary_screen.dart';
import 'unit_screen.dart';

/// One candidate's assessment: what is recorded, what is missing, and the
/// assessor's own decisions.
class SessionScreen extends StatelessWidget {
  const SessionScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final progress = assessSession(store.register, sessionId);

    if (progress == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Assessment')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: LoudBanner(
            title: 'Not in the record',
            text:
                'This assessment is not in the record on this tablet. Nothing '
                'is shown for it, and nothing should be read into that.',
          ),
        ),
      );
    }

    final s = progress.session;
    final missing = store.missingEvidence(sessionId);

    return Scaffold(
      appBar: AppBar(title: Text(s.candidateName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final w in progress.warnings)
            LoudBanner(
              text: w,
              severity: progress.checklistLoaded
                  ? BannerSeverity.caution
                  : BannerSeverity.problem,
            ),
          if (missing.isNotEmpty)
            LoudBanner(
              title: 'Evidence files are missing',
              text:
                  '${missing.length} file(s) named in this record are not in '
                  'the evidence folder on this tablet: ${missing.join(', ')}. '
                  'The lines stay in the record; the files themselves cannot '
                  'be opened.',
            ),

          SectionCard(
            title: progress.headline,
            children: [
              FieldRow('Candidate reference', s.candidateReference),
              FieldRow(
                'Qualification',
                '${s.qualificationCode}'
                    '${progress.qualification == null ? ' — no checklist loaded' : ' · ${progress.qualification!.title}'}',
              ),
              if (progress.qualification != null)
                FieldRow(
                  'Training Regulations stated by the centre',
                  progress.qualification!.trainingRegulations,
                ),
              if (progress.qualification != null)
                FieldRow(
                  'Checklist loaded',
                  '${progress.qualification!.source.oneLine}\n'
                      'loaded by ${progress.qualification!.source.loadedBy} at '
                      '${readableTimestamp(progress.qualification!.source.loadedAt)}',
                ),
              FieldRow('Venue', s.venue),
              FieldRow('Assessor named on the session', s.assessorName),
              FieldRow('Dates', recordedVersusAsserted(s)),
              FieldRow('Opened by', s.recordedBy),
            ],
          ),

          Text(
            'Units of competency',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (progress.units.isEmpty)
            const LoudBanner(
              title: 'No units',
              text:
                  'There are no units to show. That is an absence of a '
                  'checklist, not an assessment with nothing left to do.',
            ),
          for (final u in progress.units)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '${u.unitCode}${u.unitTitle.isEmpty ? '' : ' · ${u.unitTitle}'}',
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    StateChip(u.state),
                    const SizedBox(height: 6),
                    if (u.hasChecklist)
                      Text(
                        '${u.itemsRated} of ${u.itemsTotal} criteria rated · '
                        '${u.evidenceCount} evidence item(s)',
                      ),
                    if (u.decision != null) ...[
                      const SizedBox(height: 6),
                      DecisionChip(u.decision!, overGaps: u.decisionOverGaps),
                    ] else
                      const Text('No decision recorded'),
                  ],
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: u.hasChecklist
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => UnitScreen(
                            sessionId: sessionId,
                            unitCode: u.unitCode,
                          ),
                        ),
                      )
                    : null,
              ),
            ),

          const SizedBox(height: 16),
          _OverallCard(progress: progress),

          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SummaryScreen(sessionId: sessionId),
              ),
            ),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Competency Assessment Result Summary'),
          ),

          const SizedBox(height: 24),
          Text('Audit trail', style: Theme.of(context).textTheme.titleLarge),
          Text(
            'Every line ever written for this assessment, in the order it was '
            'written. Corrections are new lines; nothing is edited and nothing '
            'is removed.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          for (final e in store.register.entriesForSession(sessionId))
            _AuditTile(entry: e, superseded: store.register.isSuperseded(e.id)),
        ],
      ),
    );
  }
}

/// The assessor's result for the whole qualification. The app offers the two
/// buttons and records whichever the assessor presses; it never pre-selects
/// one and never fills one in.
class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.progress});

  final SessionProgress progress;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final overall = progress.overallDecision;

    return SectionCard(
      title: 'Overall result',
      children: [
        Text(
          'The competency decision is the accredited assessor’s. This app '
          'does not work one out from the ratings and will not show one until '
          'the assessor records it as theirs.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        if (overall != null) ...[
          DecisionChip(overall),
          if (overall.basis.isNotEmpty) ...[
            const SizedBox(height: 8),
            FieldRow('Basis stated by the assessor', overall.basis),
          ],
          const SizedBox(height: 8),
          Text(
            'Recorded at ${readableTimestamp(overall.recordedAt)}'
            '${overall.isCorrection ? ' — this corrects ${overall.supersedesId}: ${overall.supersedeReason}' : ''}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => recordDecisionDialog(
              context,
              sessionId: progress.session.sessionId,
              unitCode: '',
              what: 'the overall result',
              correctsId: overall.id,
            ),
            child: const Text('Correct the recorded result'),
          ),
        ] else ...[
          const Text('NO OVERALL RESULT RECORDED'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: store.canRecord && progress.checklistLoaded
                ? () => recordDecisionDialog(
                    context,
                    sessionId: progress.session.sessionId,
                    unitCode: '',
                    what: 'the overall result',
                  )
                : null,
            child: const Text('Record the assessor’s overall result'),
          ),
          if (progress.anyGap)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'The record still has gaps. The assessor may still record a '
                'result; it will be marked as recorded over an incomplete '
                'record.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
        ],
      ],
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry, required this.superseded});

  final Entry entry;
  final bool superseded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${readableTimestamp(entry.recordedAt)} · ${entry.recordedBy}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            entry.kindLabel,
            style: theme.textTheme.bodyLarge?.copyWith(
              decoration: superseded ? TextDecoration.lineThrough : null,
            ),
          ),
          if (superseded)
            const Text(
              'SUPERSEDED by a later correction — kept in the record.',
            ),
          if (entry.isCorrection)
            Text(
              'Corrects ${entry.supersedesId}: ${entry.supersedeReason}',
              style: theme.textTheme.bodyMedium,
            ),
          Text(entry.id, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
