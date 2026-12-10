import 'package:aqdy/core/error/failures.dart';
import 'package:aqdy/core/error/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Success', () {
    test('stores the successful value', () {
      const result = Result<int>.success(42);

      expect(result, isA<Success<int>>());
      expect((result as Success<int>).value, 42);
    });

    test('when calls the success callback', () {
      const result = Result<int>.success(42);

      final output = result.when(
        success: (value) => 'success:$value',
        failure: (failure) => 'failure:${failure.message}',
      );

      expect(output, 'success:42');
    });

    test('equal values are equal', () {
      expect(
        const Result<int>.success(42),
        const Result<int>.success(42),
      );

      expect(
        const Result<int>.success(42),
        isNot(const Result<int>.success(43)),
      );
    });
  });

  group('ResultFailure', () {
    test('stores the failure', () {
      const failure = NetworkFailure('Offline');
      const result = Result<int>.failure(failure);

      expect(result, isA<ResultFailure<int>>());
      expect((result as ResultFailure<int>).failure, failure);
    });

    test('when calls the failure callback', () {
      const result = Result<int>.failure(
        ServerFailure('Unavailable', statusCode: 503),
      );

      final output = result.when(
        success: (value) => 'success:$value',
        failure: (failure) {
          final serverFailure = failure as ServerFailure;
          return '${failure.message}:${serverFailure.statusCode}';
        },
      );

      expect(output, 'Unavailable:503');
    });

    test('equal failures are equal', () {
      expect(
        const Result<int>.failure(NetworkFailure('Offline')),
        const Result<int>.failure(NetworkFailure('Offline')),
      );

      expect(
        const Result<int>.failure(NetworkFailure('Offline')),
        isNot(
          const Result<int>.failure(NetworkFailure('Timeout')),
        ),
      );
    });
  });
}
