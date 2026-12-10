/// Stores small sensitive values such as authentication tokens.
///
/// Implementations must never log stored keys or values.
abstract interface class SecureStore {
  /// Returns null when no value exists for [key].
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}
