import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'serialized_schema.dart';

part 'app_database.g.dart';

@DataClassName('StoredJob')
class Jobs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get url => text().unique()();
  TextColumn get title => text()();
  TextColumn get excerpt => text()();
  TextColumn get categories => text()();
  IntColumn get sourceId => integer().nullable()();
  DateTimeColumn get postedAt => dateTime().nullable()();
  DateTimeColumn get deadline => dateTime().nullable()();
  DateTimeColumn get firstSeenAt => dateTime()();
  TextColumn get matchedTerms => text()();
  IntColumn get score => integer()();
  BoolColumn get isMatch => boolean()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  BoolColumn get isSaved => boolean().withDefault(const Constant(false))();
  BoolColumn get isDismissed => boolean().withDefault(const Constant(false))();
  BoolColumn get notified => boolean().withDefault(const Constant(false))();
  TextColumn get bodyCache => text().nullable()();
  TextColumn get applyLinks => text().nullable()();
}

class SeenUrls extends Table {
  TextColumn get url => text()();
  DateTimeColumn get firstSeenAt => dateTime()();
  @override
  Set<Column> get primaryKey => {url};
}

class RunLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get durationMs => integer()();
  IntColumn get fetchedCount => integer()();
  IntColumn get newCount => integer()();
  IntColumn get matchCount => integer()();
  TextColumn get source => text()();
  TextColumn get error => text().nullable()();
}

class RuntimeValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('StoredAlert')
class JobAlerts extends Table {
  IntColumn get jobId =>
      integer().references(Jobs, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {jobId};
}

@DriftDatabase(tables: [Jobs, SeenUrls, RunLogs, RuntimeValues, JobAlerts])
class AppDatabase extends _$AppDatabase {
  /// The optional executor is for isolated tests. File-backed app connections
  /// use this constructor without an executor, or [AppDatabase.file], so schema
  /// initialization always goes through the serialized native factory.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());
  AppDatabase.file(File file) : super(_native(file));
  @override
  int get schemaVersion => 2;
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(jobAlerts);
        // Preserve existing matches and their read state during the upgrade.
        await customStatement(
          'INSERT OR IGNORE INTO job_alerts (job_id, created_at, is_read) '
          'SELECT id, first_seen_at, is_read FROM jobs WHERE is_match = 1',
        );
      }
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA busy_timeout = 10000');
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
  static QueryExecutor _open() => LazyDatabase(() async {
    final dir = await getApplicationSupportDirectory();
    return _native(File(p.join(dir.path, 'jobseeker.sqlite')));
  });

  static QueryExecutor _native(File file) => NativeDatabase.createInBackground(
    file,
    // SerializedSchema owns the version read/write inside one transaction.
    enableMigrations: false,
    setup: (sqlite) {
      // Waiting is bounded and runs on the database isolate. Correctness
      // comes from the transaction and version recheck, not this timeout.
      sqlite.execute('PRAGMA busy_timeout = 10000');
      sqlite.execute('PRAGMA foreign_keys = ON');
      // Preserve the stored journal mode. Changing DELETE to WAL here would
      // introduce a separate exclusive-lock race before serialized migration.
      // Repository writes reserve the writer explicitly in either mode.
    },
  ).interceptWith(SerializedSchema(), sticky: false);
}
