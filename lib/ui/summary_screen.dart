import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'common.dart';

/// The Competency Assessment Result Summary as this app lays it out.
///
/// The layout notice is on the screen, on the sheet itself, in the README and
/// on the explainer page: this is the app's own working layout, not a TESDA
/// form, and it must be checked against TESDA's current prescribed form before
/// anything is submitted.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  final _handedTo = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _handedTo.dispose();
    super.dispose();
  }

  Future<void> _issue() async {
    final store = RegisterScope.read(context);
    setState(() => _busy = true);
    final error = await store.issueSummary(
      widget.sessionId,
      handedTo: _handedTo.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showProblem(context, error);
    } else {
      showDone(context, 'Copy recorded and handed to the share sheet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final copies = store.register.summaryCopies(widget.sessionId);
    final text = store.previewSummary(widget.sessionId);

    return Scaffold(
      appBar: AppBar(title: const Text('Result Summary')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const LayoutNotice(),
          Text(
            copies == 0
                ? 'No copy has been issued yet. This is a preview; nothing is '
                      'recorded by looking at it.'
                : '$copies cop${copies == 1 ? 'y' : 'ies'} already issued. '
                      'Issuing another records it as a further copy.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.all(Radius.circular(12)),
            ),
            child: SelectableText(
              text,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: ['Courier', 'monospace'],
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _handedTo,
            decoration: const InputDecoration(
              labelText: 'Handed to (optional)',
              helperText:
                  'Recorded so the centre can tell which copy went where.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy || !store.canRecord ? null : _issue,
            icon: const Icon(Icons.ios_share),
            label: Text(_busy ? 'Working…' : 'Record this copy and share it'),
          ),
          const SizedBox(height: 8),
          Text(
            'Sharing hands the sheet to this tablet’s own share sheet — '
            'the app sends nothing itself. Evidence files are not attached: '
            'they are photographs and video of a person and stay in this '
            'app’s private folder.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
