import 'dart:io';

import 'package:drift/drift.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';

void main() {
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  tearDown(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
  });
  test('independent UI and worker connections can initialize the same new database', () async {
    final dir = await Directory.systemTemp.createTemp('jobseeker-db-');
    final file = File('${dir.path}${Platform.pathSeparator}test.sqlite');
    final ui = AppDatabase.file(file), worker = AppDatabase.file(file);
    try {
      final counts = await Future.wait([
        ui.customSelect('SELECT COUNT(*) AS n FROM jobs').getSingle(),
        worker.customSelect('SELECT COUNT(*) AS n FROM jobs').getSingle(),
      ]);
      expect(counts.map((row) => row.read<int>('n')), [0, 0]);
      final now = DateTime.now().toUtc();
      final leases = await Future.wait([
        JobRepository(ui).acquire(now),
        JobRepository(worker).acquire(now),
      ]);
      expect(leases.where((held) => held), hasLength(1));
    } finally {
      await ui.close();
      await worker.close();
      for (final suffix in ['', '-wal', '-shm']) {
        final artifact = File('${file.path}$suffix');
        if (await artifact.exists()) await artifact.delete();
      }
      await dir.delete();
    }
  });
}
