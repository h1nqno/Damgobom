import 'package:web/web.dart' as web;

import 'store.dart';

LocalStore createLocalStore() => BrowserStore();

class BrowserStore implements LocalStore {
  static const key = 'damgobom.library.v1';
  @override
  Future<String?> read() async => web.window.localStorage.getItem(key);
  @override
  Future<void> write(String value) async =>
      web.window.localStorage.setItem(key, value);
}
