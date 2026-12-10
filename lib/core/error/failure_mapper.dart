import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/error/failures.dart';

class FailureMapper {
  const FailureMapper();

  Failure map(Object error) {
    if (error is ServerException) {
      return ServerFailure(
        error.message,
        statusCode: error.statusCode,
      );
    }

    if (error is NetworkException) {
      return NetworkFailure(error.message);
    }

    if (error is CacheException) {
      return CacheFailure(error.message);
    }

    // Useful when a repository already has a domain failure.
    if (error is Failure) {
      return error;
    }

    // Do not expose arbitrary error messages: they can contain sensitive data.
    return const UnknownFailure('An unexpected error occurred.');
  }
}
