import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/assessment.dart';
import '../domain/dates.dart';
import 'app_scope.dart';
import 'checklist_screen.dart';
import 'common.dart';
import 'session_form.dart';
import 'session_screen.dart';
import 'settings_screen.dart';

/// The centre's list of assessments, with everything that is wrong said first.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final register = store.register;
    final sessions = register.sessions;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Competency assessment record'),
        actions: [
          IconButton(
            tooltip: 'CBC checklists',
            icon: const Icon(Icons.checklist),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ChecklistScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (store.loadNote != null)
            LoudBanner(
              title: 'The stored record could not be read',
              text: store.loadNote!,
              onDismiss: store.dismissLoadNote,
            ),
          if (!store.isPersistent)
            const LoudBanner(
              title: 'Nothing is being kept',
              text:
                  'This device gave the app no storage. You can record, but '
                  'everything disappears when the app closes. Do not use it '
                  'for a real assessment.',
            ),
          if (store.saveError != null)
            LoudBanner(
              title: 'The last line was not stored',
              text: store.saveError!,
            ),
          if (!store.canRecord)
            LoudBanner(
              title: 'No assessor name set',
              text: RegisterStore.noOperator,
              severity: BannerSeverity.caution,
            ),
          if (register.library.isEmpty)
            const LoudBanner(
              title: 'No CBC checklist is loaded',
              text:
                  'This app ships no competency content. Until the centre '
                  'loads its own checklist file there is nothing to assess '
                  'against, and no decision can be recorded.',
              severity: BannerSeverity.caution,
            ),

          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SessionFormPage()),
            ),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Start an assessment'),
          ),
          const SizedBox(height: 20),

          Text('Assessments', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No assessments recorded yet. Nothing here means nothing has '
                'been recorded — it does not mean everybody passed.',
              ),
            ),
          for (final s in sessions.reversed)
            Builder(
              builder: (context) {
                final progress = assessSession(register, s.sessionId);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(s.candidateName),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.qualificationCode}'
                          '${progress?.qualification == null ? '' : ' · ${progress!.qualification!.title}'}',
                        ),
                        Text(
                          'Assessment date entered ${s.assessmentDate} · '
                          'opened ${readableTimestamp(s.recordedAt)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          progress?.headline ?? 'Not in the record',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if ((progress?.warnings.length ?? 0) > 0)
                          Text(
                            '${progress!.warnings.length} point(s) a reader '
                            'must not miss',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                      ],
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SessionScreen(sessionId: s.sessionId),
                      ),
                    ),
                  ),
                );
              },
            ),

          const SizedBox(height: 24),
          const LoudBanner(
            title: 'What this app is',
            text:
                'It records what the assessor did and what the assessor '
                'decided. It does not judge anybody, does not work out a '
                'result, and does not certify anybody — certification is '
                'TESDA’s. Programme registration against Training '
                'Regulations is a different job, done by a different tool.',
            severity: BannerSeverity.note,
          ),
        ],
      ),
    );
  }
}
