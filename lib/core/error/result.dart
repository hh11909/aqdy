import 'package:aqdy/core/error/failures.dart';
import 'package:equatable/equatable.dart';

sealed class Result<T> extends Equatable {
  const Result._();

  const factory Result.success(T value) = Success<T>;

  const factory Result.failure(Failure failure) = ResultFailure<T>;

  R when<R>({
    required R Function(T value) success,
    required R Function(Failure failure) failure,
  }) {
    return switch (this) {
      Success<T>(value: final result) => success(result),
      ResultFailure<T>(failure: final resultFailure) => failure(
        resultFailure,
      ),
    };
  }
}

final class Success<T> extends Result<T> {
  const Success(this.value) : super._();

  final T value;

  @override
  List<Object?> get props => [value];
}

final class ResultFailure<T> extends Result<T> {
  const ResultFailure(this.failure) : super._();

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
