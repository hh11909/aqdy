import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/shared_preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _FakeSharedPreferencesAsync preferences;
  late SharedPreferencesStore store;

  setUp(() {
    preferences = _FakeSharedPreferencesAsync({
      'enabled': true,
      'launchCount': 7,
      'locale': 'en',
    });
    store = SharedPreferencesStore(preferences);
  });

  test('reads seeded bool, int, and string values', () async {
    expect(await store.getBool('enabled'), isTrue);
    expect(await store.getInt('launchCount'), 7);
    expect(await store.getString('locale'), 'en');
  });

  test('returns null for missing values', () async {
    expect(await store.getBool('missingBool'), isNull);
    expect(await store.getInt('missingInt'), isNull);
    expect(await store.getString('missingString'), isNull);
  });

  test('getBool maps an incorrect stored type to CacheException', () async {
    final wrongTypeStore = SharedPreferencesStore(
      _FakeSharedPreferencesAsync({'value': 'not-a-bool'}),
    );

    await expectLater(
      wrongTypeStore.getBool('value'),
      throwsA(
        isA<CacheException>().having(
          (error) => error.message,
          'generic message',
          'Preferences storage operation failed.',
        ),
      ),
    );
  });

  test('getInt maps an incorrect stored type to CacheException', () async {
    final wrongTypeStore = SharedPreferencesStore(
      _FakeSharedPreferencesAsync({'value': 'not-an-int'}),
    );

    await expectLater(
      wrongTypeStore.getInt('value'),
      throwsA(
        isA<CacheException>().having(
          (error) => error.message,
          'generic message',
          'Preferences storage operation failed.',
        ),
      ),
    );
  });

  test('getString maps an incorrect stored type to CacheException', () async {
    final wrongTypeStore = SharedPreferencesStore(
      _FakeSharedPreferencesAsync({'value': 7}),
    );

    await expectLater(
      wrongTypeStore.getString('value'),
      throwsA(
        isA<CacheException>().having(
          (error) => error.message,
          'generic message',
          'Preferences storage operation failed.',
        ),
      ),
    );
  });

  test('writes values that can be read back', () async {
    await store.setBool('enabled', false);
    await store.setInt('launchCount', 8);
    await store.setString('locale', 'ar');

    expect(await store.getBool('enabled'), isFalse);
    expect(await store.getInt('launchCount'), 8);
    expect(await store.getString('locale'), 'ar');
  });

  test('remove deletes a value without exposing its contents', () async {
    await store.remove('locale');

    expect(await store.getString('locale'), isNull);
  });

  final operations = <String, Future<void> Function()>{
    'getBool': () async => store.getBool('enabled'),
    'getInt': () async => store.getInt('launchCount'),
    'getString': () async => store.getString('locale'),
    'setBool': () => store.setBool('enabled', false),
    'setInt': () => store.setInt('launchCount', 8),
    'setString': () => store.setString('locale', 'private-value'),
    'remove': () => store.remove('locale'),
  };

  for (final operation in operations.entries) {
    test('${operation.key} maps plugin exceptions to CacheException', () async {
      store = SharedPreferencesStore(
        _FakeSharedPreferencesAsync(
          const {},
          Exception('plugin-sensitive-detail'),
        ),
      );

      await expectLater(
        operation.value(),
        throwsA(
          isA<CacheException>().having(
            (error) => error.message,
            'generic message',
            'Preferences storage operation failed.',
          ),
        ),
      );
    });
  }
}

final class _FakeSharedPreferencesAsync implements SharedPreferencesAsync {
  _FakeSharedPreferencesAsync([
    Map<String, Object> initialValues = const {},
    this.exception,
  ]) : values = Map.of(initialValues);

  final Map<String, Object> values;
  final Exception? exception;

  @override
  Future<bool?> getBool(String key) async {
    return _guard(() => values[key] as bool?);
  }

  @override
  Future<int?> getInt(String key) async {
    return _guard(() => values[key] as int?);
  }

  @override
  Future<String?> getString(String key) async {
    return _guard(() => values[key] as String?);
  }

  @override
  Future<void> setBool(String key, bool value) async {
    _guard(() => values[key] = value);
  }

  @override
  Future<void> setInt(String key, int value) async {
    _guard(() => values[key] = value);
  }

  @override
  Future<void> setString(String key, String value) async {
    _guard(() => values[key] = value);
  }

  @override
  Future<void> remove(String key) async {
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
