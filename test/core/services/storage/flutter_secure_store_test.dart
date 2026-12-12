import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/flutter_secure_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeFlutterSecureStorage storage;
  late FlutterSecureStore store;

  setUp(() {
    storage = _FakeFlutterSecureStorage({'token': 'initial-token'});
    store = FlutterSecureStore(storage);
  });

  test('reads an existing value and returns null for a missing key', () async {
    expect(await store.read('token'), 'initial-token');
    expect(await store.read('missing'), isNull);
  });

  test('writes new values and overwrites existing values', () async {
    await store.write('session', 'session-value');
    await store.write('token', 'updated-token');

    expect(await store.read('session'), 'session-value');
    expect(await store.read('token'), 'updated-token');
  });

  test('delete removes a value', () async {
    await store.delete('token');

    expect(await store.read('token'), isNull);
  });

  final operations = <String, Future<void> Function()>{
    'read': () async => store.read('token'),
    'write': () => store.write('token', 'replacement-secret'),
    'delete': () => store.delete('token'),
  };

  for (final operation in operations.entries) {
    test('${operation.key} maps plugin exceptions to CacheException', () async {
      storage.exception = Exception('plugin-sensitive-detail');

      await expectLater(
        operation.value(),
        throwsA(
          isA<CacheException>().having(
            (error) => error.message,
            'generic message',
            'Secure storage operation failed.',
          ),
        ),
      );
    });
  }
}

final class _FakeFlutterSecureStorage implements FlutterSecureStorage {
  _FakeFlutterSecureStorage([Map<String, String> initialValues = const {}])
    : values = Map.of(initialValues);

  final Map<String, String> values;
  Exception? exception;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return _guard(() => values[key]);
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _guard(() => values[key] = value!);
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _guard(() => values.remove(key));
  }

  T _guard<T>(T Function() operation) {
    final error = exception;
    if (error != null) {
      throw error;
    }
    return operation();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
