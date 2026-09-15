abstract interface class LocalStore {
  Future<String?> read();
  Future<void> write(String value);
}
