import 'package:aqdy/core/error/exceptions.dart';
import 'package:dio/dio.dart';

class DioExceptionMapper {
  const DioExceptionMapper();

  Exception map(DioException error) {
    return switch (error.type) {
      DioExceptionType.badResponse => ServerException(
        'The server returned an error.',
        statusCode: error.response?.statusCode,
      ),
      DioExceptionType.badCertificate => const NetworkException(
        'The secure connection could not be verified.',
      ),
      DioExceptionType.cancel => const NetworkException(
        'The request was cancelled.',
      ),
      _ => const NetworkException(
        'A network error occurred.',
      ),
    };
  }
}
