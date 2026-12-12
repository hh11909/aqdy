import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesStore implements PreferencesStore {
  const SharedPreferencesStore(this._preferences);

  final SharedPreferencesAsync _preferences;

  @override
  Future<bool?> getBool(String key) {
    return _guard(() => _preferences.getBool(key));
  }

  @override
  Future<int?> getInt(String key) {
    return _guard(() => _preferences.getInt(key));
  }

  @override
  Future<String?> getString(String key) {
    return _guard(() => _preferences.getString(key));
  }

  @override
  Future<void> setBool(String key, bool value) {
    return _guard(() => _preferences.setBool(key, value));
  }

  @override
  Future<void> setInt(String key, int value) {
    return _guard(() => _preferences.setInt(key, value));
  }

  @override
  Future<void> setString(String key, String value) {
    return _guard(() => _preferences.setString(key, value));
  }

  @override
  Future<void> remove(String key) {
    return _guard(() => _preferences.remove(key));
  }

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on Exception {
      // Do not include preference values or plugin error details here.
      throw const CacheException('Preferences storage operation failed.');
    } on TypeError {
      throw const CacheException('Preferences storage operation failed.');
    }
  }
}
