import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'common.dart';

/// The centre, the assessor, and the centre's own evidence policy. Nothing on
/// this screen is a TESDA figure: the app has none.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _centre = TextEditingController();
  final _centreAccreditation = TextEditingController();
  final _assessor = TextEditingController();
  final _assessorAccreditation = TextEditingController();
  int _minEvidence = 1;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final s = RegisterScope.read(context).register.settings;
    _centre.text = s.centreName;
    _centreAccreditation.text = s.centreAccreditation;
    _assessor.text = s.assessorName;
    _assessorAccreditation.text = s.assessorAccreditation;
    _minEvidence = s.minEvidencePerUnit;
  }

  @override
  void dispose() {
    _centre.dispose();
    _centreAccreditation.dispose();
    _assessor.dispose();
    _assessorAccreditation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    await store.saveSettings(
      store.register.settings.copyWith(
        centreName: _centre.text.trim(),
        centreAccreditation: _centreAccreditation.text.trim(),
        assessorName: _assessor.text.trim(),
        assessorAccreditation: _assessorAccreditation.text.trim(),
        minEvidencePerUnit: _minEvidence,
      ),
    );
    if (!mounted) return;
    showDone(context, 'Saved.');
  }

  Future<void> _export() async {
    final store = RegisterScope.read(context);
    final error = await store.exportRegisterCsv();
    if (!mounted) return;
    if (error != null) showProblem(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: 'Who is recording',
            children: [
              TextField(
                controller: _assessor,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Accredited assessor at this tablet',
                  helperText:
                      'Every line written to the record carries this name. '
                      'Nothing can be recorded until it is filled in.',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _assessorAccreditation,
                decoration: const InputDecoration(
                  labelText: 'Assessor accreditation number as stated',
                  helperText: 'Recorded as given. This app verifies nothing.',
                ),
              ),
            ],
          ),
          SectionCard(
            title: 'Assessment centre',
            children: [
              TextField(
                controller: _centre,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Centre name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _centreAccreditation,
                decoration: const InputDecoration(
                  labelText: 'Centre accreditation as stated',
                ),
              ),
            ],
          ),
          SectionCard(
            title: 'This centre’s evidence policy',
            children: [
              Text(
                'How many photos or videos this centre wants per unit before '
                'it calls the unit’s evidence complete. This is the '
                'centre’s own figure — the app has no view on how much '
                'evidence is enough, and this is not a TESDA requirement. '
                'Criteria whose source document marks evidence as required are '
                'tracked separately, from the loaded file.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('$_minEvidence per unit'),
                  Expanded(
                    child: Slider(
                      value: _minEvidence.toDouble(),
                      min: 0,
                      max: 10,
                      divisions: 10,
                      label: '$_minEvidence',
                      onChanged: (v) =>
                          setState(() => _minEvidence = v.round()),
                    ),
                  ),
                ],
              ),
            ],
          ),
          FilledButton(onPressed: _save, child: const Text('Save')),

          const SizedBox(height: 24),
          SectionCard(
            title: 'Where the record is kept',
            children: [
              Text(
                store.storageLocation,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              const LoudBanner(
                title: 'Who can read the evidence',
                text:
                    'Anyone who can unlock this tablet and open this app can '
                    'see every candidate’s name, ratings, photos and '
                    'video. The app has no password of its own: a device lock '
                    'and the centre’s own custody of the tablet are the '
                    'only protection. On Android, another app cannot read this '
                    'app’s private folder, but anyone with physical '
                    'access, a backup of the device, or a factory-restore can. '
                    'Photographs and video of candidates are personal data.',
                severity: BannerSeverity.caution,
              ),
              const SizedBox(height: 4),
              Text(
                'There is no cloud copy. If the tablet is lost, so is the '
                'record — export the CSV regularly and keep it somewhere the '
                'centre controls. The CSV names candidates: it is personal '
                'data too.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Export the register as CSV'),
              ),
            ],
          ),

          SectionCard(
            title: 'What this app will not do',
            children: [
              Text(
                '• It never works out a competency decision. Every decision in '
                'the record was pressed by an assessor and carries their name.\n'
                '• It ships no CBC content. The checklists are the '
                'centre’s own, loaded from its own file, stamped with the '
                'source and version it loaded.\n'
                '• It does not edit and does not delete. A correction is a new '
                'line that names the one it replaces; the original stays '
                'readable.\n'
                '• It does not certify anybody and is not a submission to '
                'TESDA.\n'
                '• It does not register a programme against Training '
                'Regulations — that is a different job and a different tool '
                '(tesda-utpras-program-registration).\n'
                '• It makes no network calls at all.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                '${store.register.entries.length} line(s) in the record · '
                '${store.register.sessions.length} assessment(s) · '
                '${store.register.library.qualifications.length} checklist(s) '
                'loaded',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
