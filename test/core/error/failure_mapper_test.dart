import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/error/failure_mapper.dart';
import 'package:aqdy/core/error/failures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = FailureMapper();

  test('maps ServerException and preserves message and statusCode', () {
    final result = mapper.map(
      const ServerException(
        'Server unavailable',
        statusCode: 503,
      ),
    );

    expect(result, isA<ServerFailure>());

    final failure = result as ServerFailure;
    expect(failure.message, 'Server unavailable');
    expect(failure.statusCode, 503);
  });

  test('maps NetworkException', () {
    final result = mapper.map(
      const NetworkException('No connection'),
    );

    expect(result, isA<NetworkFailure>());
    expect(result.message, 'No connection');
  });

  test('maps CacheException', () {
    final result = mapper.map(
      const CacheException('Cache unavailable'),
    );

    expect(result, isA<CacheFailure>());
    expect(result.message, 'Cache unavailable');
  });

  test('returns an existing Failure unchanged', () {
    const failure = ValidationFailure('Invalid input');

    final result = mapper.map(failure);

    expect(result, same(failure));
  });

  test('maps unexpected errors without exposing sensitive details', () {
    final result = mapper.map(
      Exception('Sensitive contract contents'),
    );

    expect(result, isA<UnknownFailure>());
    expect(result.message, 'An unexpected error occurred.');
    expect(result.message, isNot(contains('Sensitive contract contents')));
  });
}
