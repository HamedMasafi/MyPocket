import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'backup_service.dart';
import 'ids.dart';

class SyncBackup {
  Future<Directory> directory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/sync-backups')
      ..createSync(recursive: true);
  }

  Future<void> save() async {
    final dir = await directory();
    final name =
        'before-sync-${DateTime.now().toUtc().millisecondsSinceEpoch}-${newId()}.json';
    await File('${dir.path}/$name')
        .writeAsString(await BackupService().export(), flush: true);
  }

  Future<List<File>> list() async {
    final dir = await directory();
    final files = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.json'))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }
}
