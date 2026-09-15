import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'store.dart';

LocalStore createLocalStore() => FileStore();

class FileStore implements LocalStore {
  Future<File> _file() async => File(
    '${(await getApplicationDocumentsDirectory()).path}/library-v1.json',
  );
  @override
  Future<String?> read() async {
    final file = await _file();
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String value) async {
    final file = await _file();
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(value, flush: true);
    await temporary.rename(file.path);
  }
}
