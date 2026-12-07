import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/apk_download.dart';
import 'apk_transport.dart';

abstract interface class ApkDownloadFile {
  Future<void> write(List<int> bytes);
  Future<void> finish();
  Stream<List<int>> read();
  Future<String> promote();
  Future<void> delete();
}

abstract interface class ApkDownloadStore {
  /// Acquires an OS lock before cleaning abandoned attempts or creating a file.
  Future<ApkDownloadFile> create();
}

class PrivateApkDownloadStore implements ApkDownloadStore {
  PrivateApkDownloadStore({Future<Directory> Function()? temporaryDirectory})
    : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;
  final Future<Directory> Function() _temporaryDirectory;

  @override
  Future<ApkDownloadFile> create() async {
    final temporary = await _temporaryDirectory();
    final root = Directory(p.join(temporary.absolute.path, 'careerping-apk'));
    await root.create(recursive: true);
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const ApkDownloadException(ApkDownloadFailure.storage);
    }
    // POSIX file locks belong to a process, so another isolate can acquire
    // the same lock. Reserve a Flutter-engine-wide slot BEFORE opening it.
    final port = ReceivePort();
    final gateName = 'careerping.apk:${await root.resolveSymbolicLinks()}';
    if (!IsolateNameServer.registerPortWithName(port.sendPort, gateName)) {
      port.close();
      throw const ApkDownloadException(ApkDownloadFailure.busy);
    }
    var gateReleased = false;
    void releaseGate() {
      if (gateReleased) return;
      gateReleased = true;
      IsolateNameServer.removePortNameMapping(gateName);
      port.close();
    }

    RandomAccessFile? lock;
    try {
      lock = await File(p.join(root.path, 'download.lock'))
          .open(mode: FileMode.append);
      await lock.lock(FileLock.exclusive);
    } catch (error) {
      try {
        await lock?.close();
      } finally {
        releaseGate();
      }
      if (lock == null) rethrow;
      throw const ApkDownloadException(ApkDownloadFailure.busy);
    }
    Directory? attempt;
    try {
      await for (final entry in root.list(followLinks: false)) {
        if (entry is Directory &&
            p.basename(entry.path).startsWith('attempt-') &&
            p.isWithin(root.absolute.path, entry.absolute.path)) {
          await _removeAttempt(root, entry);
        }
      }
      attempt = await root.createTemp('attempt-');
      final handle = await File(p.join(attempt.path, 'payload.part'))
          .open(mode: FileMode.write);
      return _PrivateFile(root, attempt, handle, lock, releaseGate);
    } catch (_) {
      try {
        if (attempt != null) await _removeAttempt(root, attempt);
      } finally {
        try {
          await lock.unlock();
        } finally {
          try {
            await lock.close();
          } finally {
            releaseGate();
          }
        }
      }
      rethrow;
    }
  }
}

Future<void> _removeAttempt(Directory root, Directory attempt) async {
  if (!p.isWithin(root.absolute.path, attempt.absolute.path) ||
      !p.basename(attempt.path).startsWith('attempt-') ||
      await FileSystemEntity.type(attempt.path, followLinks: false) !=
          FileSystemEntityType.directory) {
    throw const ApkDownloadException(ApkDownloadFailure.cleanup);
  }
  // Delete only our two fixed names, never recurse or follow directory links.
  for (final name in ['payload.part', 'payload.apk']) {
    final path = p.join(attempt.path, name);
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.file) await File(path).delete();
    if (type == FileSystemEntityType.link) await Link(path).delete();
  }
  await attempt.delete();
}

class _PrivateFile implements ApkDownloadFile {
  _PrivateFile(
    this.root,
    this.directory,
    this._writer,
    this._lock,
    this._releaseGate,
  );
  final Directory root, directory;
  final RandomAccessFile _writer, _lock;
  final void Function() _releaseGate;
  bool _finished = false, _deleted = false, _lockClosed = false;
  String get _part => p.join(directory.path, 'payload.part');
  @override
  Future<void> write(List<int> bytes) async {
    await _writer.writeFrom(bytes);
  }

  @override
  Future<void> finish() async {
    if (_finished) return;
    try {
      await _writer.flush();
    } finally {
      await _writer.close();
      _finished = true;
    }
  }

  @override
  Stream<List<int>> read() => File(_part).openRead();
  @override
  Future<String> promote() async =>
      (await File(_part).rename(p.join(directory.path, 'payload.apk'))).path;
  @override
  Future<void> delete() async {
    if (_deleted) return;
    try {
      // A failed flush must not prevent removal of rejected bytes. finish()
      // always attempts to close the writer before propagating its error.
      try {
        await finish();
      } catch (_) {
        /* Deletion below still runs. */
      }
      await _removeAttempt(root, directory);
      _deleted = true;
    } finally {
      if (!_lockClosed) {
        try {
          await _lock.unlock();
        } finally {
          try {
            await _lock.close();
          } finally {
            _lockClosed = true;
            _releaseGate();
          }
        }
      }
    }
  }
}
