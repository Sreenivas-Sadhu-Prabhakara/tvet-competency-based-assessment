import 'package:flutter/material.dart';

import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';
import 'session_screen.dart';

/// Opens an assessment. The candidate's details and the day the centre says
/// the assessment happened; the app stamps its own clock on separately.
class SessionFormPage extends StatefulWidget {
  const SessionFormPage({super.key});

  @override
  State<SessionFormPage> createState() => _SessionFormPageState();
}

class _SessionFormPageState extends State<SessionFormPage> {
  final _name = TextEditingController();
  final _reference = TextEditingController();
  final _date = TextEditingController();
  final _venue = TextEditingController();
  final _assessor = TextEditingController();
  final _accreditation = TextEditingController();
  String _qualificationCode = '';
  bool _busy = false;
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final store = RegisterScope.read(context);
    _date.text = store.today();
    _assessor.text = store.register.settings.assessorName;
    _accreditation.text = store.register.settings.assessorAccreditation;
    final loaded = store.register.library.qualifications;
    if (loaded.length == 1) _qualificationCode = loaded.first.code;
  }

  @override
  void dispose() {
    _name.dispose();
    _reference.dispose();
    _date.dispose();
    _venue.dispose();
    _assessor.dispose();
    _accreditation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final id = await store.openSession(
        candidateName: _name.text,
        candidateReference: _reference.text,
        qualificationCode: _qualificationCode,
        assessmentDate: _date.text.trim(),
        venue: _venue.text,
        assessorName: _assessor.text,
        assessorAccreditation: _accreditation.text,
      );
      if (!mounted) return;
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => SessionScreen(sessionId: id)),
      );
    } on RegisterException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showProblem(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final loaded = store.register.library.qualifications;
    final ready =
        !_busy &&
        store.canRecord &&
        _name.text.trim().isNotEmpty &&
        _qualificationCode.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Start an assessment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (loaded.isEmpty)
            const LoudBanner(
              title: 'No checklist to assess against',
              text:
                  'Load the centre’s CBC checklist file before starting '
                  'an assessment. Without it there is no list of units and no '
                  'criteria, and a decision could not be recorded against '
                  'anything.',
            ),
          const LoudBanner(
            title: 'Personal data',
            text:
                'The candidate’s name, their photos and any video stay '
                'on this tablet, in this app’s private folder. The app '
                'has no upload path and makes no network calls.',
            severity: BannerSeverity.note,
          ),

          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Candidate name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reference,
            decoration: const InputDecoration(
              labelText: 'Candidate reference (the centre’s own)',
              helperText: 'Whatever the centre files this application under.',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _qualificationCode.isEmpty
                ? null
                : _qualificationCode,
            isExpanded:
                true, // qualification titles are long; let them ellipsis
            decoration: const InputDecoration(labelText: 'Qualification'),
            items: [
              for (final q in loaded)
                DropdownMenuItem(
                  value: q.code,
                  child: Text(
                    '${q.code} · ${q.title}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: loaded.isEmpty
                ? null
                : (v) => setState(() => _qualificationCode = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _date,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              labelText: 'Assessment date entered by the centre (YYYY-MM-DD)',
              helperText:
                  'The day the centre says the assessment was carried out. '
                  'The app records its own clock reading separately, and '
                  'shows both when they differ.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _venue,
            decoration: const InputDecoration(labelText: 'Venue'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _assessor,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Accredited assessor for this assessment',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _accreditation,
            decoration: const InputDecoration(
              labelText: 'Assessor accreditation number as stated',
              helperText: 'Recorded as given. This app verifies nothing.',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: ready ? _save : null,
            child: const Text('Open the assessment record'),
          ),
        ],
      ),
    );
  }
}
