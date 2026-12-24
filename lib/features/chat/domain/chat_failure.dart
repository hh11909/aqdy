import 'package:aqdy/core/error/failures.dart';

/// Every error code the chat shows text for (`docs/api-contract.md`).
enum ChatErrorCode {
  validationFailed,
  unauthorized,
  planLimitReached,
  notFound,
  fileTooLarge,
  invalidFileType,
  rateLimited,

  /// The Gemini daily free-tier quota is used up until its reset.
  quotaExhausted,
  internal,
  aiFailed,
  network,

  /// The backend is waking up (502/503).
  serviceUnavailable,
  unknown,
}

/// Maps a contract `error.code` string to a [ChatErrorCode].
ChatErrorCode chatErrorCodeFromName(String? code) => switch (code) {
  'validation_failed' => ChatErrorCode.validationFailed,
  'unauthorized' => ChatErrorCode.unauthorized,
  'plan_limit_reached' => ChatErrorCode.planLimitReached,
  'not_found' => ChatErrorCode.notFound,
  'file_too_large' => ChatErrorCode.fileTooLarge,
  'invalid_file_type' => ChatErrorCode.invalidFileType,
  'rate_limited' => ChatErrorCode.rateLimited,
  'quota_exhausted' => ChatErrorCode.quotaExhausted,
  'internal' => ChatErrorCode.internal,
  'ai_failed' => ChatErrorCode.aiFailed,
  'service_unavailable' => ChatErrorCode.serviceUnavailable,
  _ => ChatErrorCode.unknown,
};

/// Maps an HTTP status to the contract code when the error body is not kept
/// by the core exception mapper.
ChatErrorCode chatErrorCodeFromStatus(int? statusCode) => switch (statusCode) {
  400 => ChatErrorCode.validationFailed,
  401 => ChatErrorCode.unauthorized,
  403 => ChatErrorCode.planLimitReached,
  404 => ChatErrorCode.notFound,
  413 => ChatErrorCode.fileTooLarge,
  415 => ChatErrorCode.invalidFileType,
  429 => ChatErrorCode.rateLimited,
  500 => ChatErrorCode.internal,
  502 => ChatErrorCode.serviceUnavailable,
  503 => ChatErrorCode.serviceUnavailable,
  _ => ChatErrorCode.unknown,
};

/// The code to show for any failure: chat codes as they are, a lost
/// connection as [ChatErrorCode.network], everything else as unknown.
ChatErrorCode chatErrorCodeOf(Failure failure) => switch (failure) {
  ChatFailure(:final code) => code,
  ServerFailure(:final statusCode) => chatErrorCodeFromStatus(statusCode),
  NetworkFailure() => ChatErrorCode.network,
  ValidationFailure() => ChatErrorCode.validationFailed,
  _ => ChatErrorCode.unknown,
};

/// A chat request or job failure. The message is only a fixed marker: it
/// never carries contract text or server messages.
final class ChatFailure extends Failure {
  const ChatFailure(this.code) : super('chat');

  final ChatErrorCode code;

  @override
  List<Object?> get props => [code];
}
