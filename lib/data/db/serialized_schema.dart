import 'package:drift/drift.dart';

/// Runs Drift's migration callbacks under SQLite's cross-connection write lock.
///
/// The native executor MUST use enableMigrations: false: this owns both the
/// version check and version write, so Drift must not write user_version again
/// after the transaction has released its lock. Apply with sticky: false so
/// ordinary application transactions don't install another opening callback.
class SerializedSchema extends QueryInterceptor {
  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(_SchemaInitializer(user));
}

class _SchemaInitializer implements QueryExecutorUser {
  _SchemaInitializer(this.user);
  final QueryExecutorUser user;

  @override
  int get schemaVersion => user.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails _) async {
    // NativeDatabase uses BEGIN IMMEDIATE for transaction executors. Acquire
    // the writer reservation BEFORE reading user_version, never promote a
    // read transaction after another connection may have changed the schema.
    final transaction = executor.beginTransaction();
    await transaction.ensureOpen(user);
    try {
      final rows = await transaction.runSelect('PRAGMA user_version', const []);
      final version = rows.single.values.single as int;
      if (schemaVersion <= 0 || version > schemaVersion) {
        throw StateError(
          'Cannot open database version $version with schema $schemaVersion.',
        );
      }
      // A competing connection may have finished creating/upgrading while we
      // waited for BEGIN IMMEDIATE. Discard its stale OpeningDetails and let
      // Drift choose onCreate/onUpgrade from the version read under the lock.
      await user.beforeOpen(
        transaction,
        OpeningDetails(version == 0 ? null : version, schemaVersion),
      );
      if (version != schemaVersion) {
        await transaction.runCustom('PRAGMA user_version = $schemaVersion');
      }
      await transaction.send();
    } catch (_) {
      // Roll back partial DDL, data backfills AND the version on failure. A
      // later connection can then safely try the same migration again.
      await transaction.rollback();
      rethrow;
    }
  }
}
