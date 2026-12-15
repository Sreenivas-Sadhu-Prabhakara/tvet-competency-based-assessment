import 'package:flutter/material.dart';

import '../domain/assessment.dart';
import '../domain/register.dart';
import '../domain/result_summary.dart';
import 'theme.dart';

/// A message the reader must not be able to skim past. Used for a checklist
/// that is not loaded, a record that could not be read, a tablet that will not
/// store anything — never for ordinary status.
class LoudBanner extends StatelessWidget {
  const LoudBanner({
    required this.text,
    this.title = '',
    this.severity = BannerSeverity.problem,
    this.onDismiss,
    super.key,
  });

  final String title;
  final String text;
  final BannerSeverity severity;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = AppTheme.inkFor(scheme.brightness, switch (severity) {
      BannerSeverity.problem => AppTheme.warnInk,
      BannerSeverity.caution => AppTheme.cautionInk,
      BannerSeverity.note => AppTheme.okInk,
    });
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.12),
        border: Border(left: BorderSide(color: ink, width: 5)),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty)
                  Text(
                    title,
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: ink),
                  ),
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close),
              tooltip: 'Dismiss',
            ),
        ],
      ),
    );
  }
}

enum BannerSeverity { problem, caution, note }

/// The notice that goes everywhere the Result Summary layout is shown.
class LayoutNotice extends StatelessWidget {
  const LayoutNotice({super.key});

  @override
  Widget build(BuildContext context) => const LoudBanner(
    title: 'This layout is not a TESDA form',
    text: layoutDisclaimer,
    severity: BannerSeverity.caution,
  );
}

/// A unit's record state, coloured. Never green for a person — only for
/// paperwork that is complete.
class StateChip extends StatelessWidget {
  const StateChip(this.state, {super.key});

  final UnitState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = AppTheme.inkFor(scheme.brightness, switch (state) {
      UnitState.noChecklistLoaded => AppTheme.warnInk,
      UnitState.nothingRecorded => AppTheme.cautionInk,
      UnitState.ratingsIncomplete => AppTheme.cautionInk,
      UnitState.evidenceIncomplete => AppTheme.cautionInk,
      UnitState.readyForDecision => AppTheme.okInk,
    });
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(color: ink.withValues(alpha: 0.5)),
      ),
      child: Text(
        state.label,
        style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );
  }
}

/// The assessor's recorded decision, attributed to them by name. The label
/// never stands alone: a bare "COMPETENT" on a screen reads as the app's
/// verdict, and it is not.
class DecisionChip extends StatelessWidget {
  const DecisionChip(this.decision, {this.overGaps = false, super.key});

  final DecisionRecorded decision;
  final bool overGaps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = AppTheme.inkFor(
      scheme.brightness,
      decision.decision == Decision.competent
          ? AppTheme.okInk
          : AppTheme.warnInk,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: ink.withValues(alpha: 0.14),
            borderRadius: const BorderRadius.all(Radius.circular(8)),
            border: Border.all(color: ink.withValues(alpha: 0.6)),
          ),
          child: Text(
            decision.decision.label,
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Recorded by ${decision.assessorName}'
          '${decision.assessorAccreditation.isEmpty ? '' : ' · ${decision.assessorAccreditation}'}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (overGaps)
          Text(
            'Recorded while the record was still incomplete.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.inkFor(scheme.brightness, AppTheme.warnInk),
            ),
          ),
      ],
    );
  }
}

/// `Label` above `value`, for read-only detail.
class FieldRow extends StatelessWidget {
  const FieldRow(this.label, this.value, {this.muted = false, super.key});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value.isEmpty ? '(not entered)' : value,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontStyle: value.isEmpty || muted
                  ? FontStyle.italic
                  : FontStyle.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

/// Shows a refusal or a problem. Nothing in this app fails quietly.
void showProblem(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 8),
      backgroundColor: AppTheme.warnInk,
      showCloseIcon: true,
    ),
  );
}

void showDone(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Asks for the reason a line is being corrected. Returns null when the user
/// backs out; never returns an empty reason.
Future<String?> askCorrectionReason(BuildContext context, String what) =>
    showDialog<String>(
      context: context,
      builder: (context) => _CorrectionReasonDialog(what: what),
    );

/// A StatefulWidget so the text controller lives and dies with the dialog's
/// own element: disposing it the moment `showDialog` returns would pull it out
/// from under the dialog's closing animation.
class _CorrectionReasonDialog extends StatefulWidget {
  const _CorrectionReasonDialog({required this.what});

  final String what;

  @override
  State<_CorrectionReasonDialog> createState() =>
      _CorrectionReasonDialogState();
}

class _CorrectionReasonDialogState extends State<_CorrectionReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Correct ${widget.what}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'The original line stays in the record and stays readable. This '
          'correction will be written as a new line that names it and says '
          'why.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Why is it being corrected?',
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Leave it alone'),
      ),
      FilledButton(
        onPressed: _reason.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _reason.text.trim()),
        child: const Text('Write the correction'),
      ),
    ],
  );
}
