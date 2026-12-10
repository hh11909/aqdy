/// Stores small, non-sensitive application preferences.
///
/// Never use this for authentication tokens, contracts, card details, or CVV.
abstract interface class PreferencesStore {
  Future<bool?> getBool(String key);

  Future<int?> getInt(String key);

  Future<String?> getString(String key);

  Future<void> setBool(String key, bool value);

  Future<void> setInt(String key, int value);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);
}
