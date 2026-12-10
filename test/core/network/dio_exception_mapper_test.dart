import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = DioExceptionMapper();

  test('badResponse maps to ServerException and preserves statusCode', () {
    final result = mapper.map(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 503,
      ),
    );

    expect(result, isA<ServerException>());

    final exception = result as ServerException;
    expect(exception.statusCode, 503);
    expect(exception.message, 'The server returned an error.');
    expect(exception.message, isNot(contains('sensitive')));
  });

  final networkErrorTypes = [
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
    DioExceptionType.badCertificate,
    DioExceptionType.connectionError,
    DioExceptionType.unknown,
  ];

  for (final type in networkErrorTypes) {
    test('$type maps to NetworkException', () {
      final result = mapper.map(_dioError(type));

      expect(result, isA<NetworkException>());
    });
  }

  test('cancel maps to NetworkException', () {
    final result = mapper.map(_dioError(DioExceptionType.cancel));

    expect(result, isA<NetworkException>());
    expect((result as NetworkException).message, 'The request was cancelled.');
  });
}

DioException _dioError(
    DioExceptionType type, {
      int? statusCode,
    }) {
  final requestOptions = RequestOptions(path: '/test');

  return DioException(
    requestOptions: requestOptions,
    type: type,
    response: statusCode == null
        ? null
        : Response<Object?>(
      requestOptions: requestOptions,
      statusCode: statusCode,
      data: 'sensitive response content',
    ),
  );
}
