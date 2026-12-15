import 'package:flutter/material.dart';

import '../domain/dates.dart';
import 'app_scope.dart';
import 'common.dart';

/// The CBC checklists the centre has loaded, each with the stamp of the
/// document and edition it came from.
class ChecklistScreen extends StatefulWidget {
  const ChecklistScreen({super.key});

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  bool _busy = false;

  Future<void> _load() async {
    final store = RegisterScope.read(context);
    setState(() => _busy = true);
    final error = await store.loadChecklistFromFile();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showProblem(context, error);
    } else {
      showDone(context, 'Checklist loaded.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final library = store.register.library;

    return Scaffold(
      appBar: AppBar(title: const Text('CBC checklists')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const LoudBanner(
            title: 'This app ships no competency content',
            text:
                'Competency-Based Curricula and Training Regulations are '
                'published TESDA documents. Their units, elements and '
                'performance criteria are not reproduced in this app and are '
                'not written from memory anywhere in it: an official-looking '
                'checklist that was wrong would fabricate the basis of '
                'somebody’s certification. The centre transcribes its own '
                'document into a JSON file and loads it here. Every '
                'qualification keeps the source and version that was loaded, '
                'and that stamp is printed on the Result Summary.',
            severity: BannerSeverity.caution,
          ),
          FilledButton.icon(
            onPressed: _busy || !store.canRecord ? null : _load,
            icon: const Icon(Icons.upload_file),
            label: Text(_busy ? 'Reading…' : 'Load a checklist file'),
          ),
          if (!store.canRecord)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Set the assessor’s name in Settings first — a load is a '
                'line in the record and carries the name of whoever made it.',
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'The file format is documented in the repository '
            '(checklists/template.json and the README). A file with one bad '
            'line loads nothing at all, and the app names the line.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),

          Text('Loaded', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (library.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nothing loaded. No qualification can be assessed against '
                'until a checklist is loaded for it.',
              ),
            ),
          for (final q in library.qualifications)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${q.code} · ${q.title}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    FieldRow(
                      'Training Regulations stated by the centre',
                      q.trainingRegulations,
                    ),
                    FieldRow('Source document', q.source.documentTitle),
                    FieldRow('Published by', q.source.publisher),
                    FieldRow('Version / edition as printed', q.source.version),
                    FieldRow('Reference in the document', q.source.reference),
                    FieldRow(
                      'Loaded by',
                      '${q.source.loadedBy} at '
                          '${readableTimestamp(q.source.loadedAt)}',
                    ),
                    FieldRow(
                      'Contents',
                      '${q.units.length} units of competency, '
                          '${q.itemCount} criteria',
                    ),
                    const SizedBox(height: 8),
                    ExpansionTile(
                      title: const Text('Units of competency'),
                      tilePadding: EdgeInsets.zero,
                      children: [
                        for (final u in q.units)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${u.code} · ${u.title}'),
                            subtitle: Text('${u.items.length} criteria'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
