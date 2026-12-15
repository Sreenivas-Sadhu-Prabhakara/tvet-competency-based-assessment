import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/device.dart';
import 'data/register_repository.dart';
import 'data/register_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A tablet that will not give the app a folder still opens the record and
  // still records — the home screen says plainly that nothing is being kept.
  RegisterRepository repository;
  try {
    final docs = await getApplicationDocumentsDirectory();
    repository = FileRegisterRepository(
      Directory('${docs.path}/competency-assessment'),
    );
  } on Exception {
    repository = InMemoryRegisterRepository();
  }
  final (initial, note) = repository.load();

  runApp(
    AssessmentApp(
      store: RegisterStore(
        repository,
        PlatformDevice(),
        initial: initial,
        loadNote: note,
      ),
    ),
  );
}

class AssessmentApp extends StatefulWidget {
  const AssessmentApp({required this.store, super.key});

  final RegisterStore store;

  @override
  State<AssessmentApp> createState() => _AssessmentAppState();
}

class _AssessmentAppState extends State<AssessmentApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Competency Assessment Recorder',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
