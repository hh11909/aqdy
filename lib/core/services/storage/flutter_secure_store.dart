import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/secure_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) {
    return _guard(() => _storage.read(key: key));
  }

  @override
  Future<void> write(String key, String value) {
    return _guard(
          () => _storage.write(
        key: key,
        value: value,
      ),
    );
  }

  @override
  Future<void> delete(String key) {
    return _guard(() => _storage.delete(key: key));
  }

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on Exception {
      // Never expose secure values or plugin error details.
      throw const CacheException('Secure storage operation failed.');
    }
  }
}
