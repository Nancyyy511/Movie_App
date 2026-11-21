import 'package:dio/dio.dart';

/// The kinds of problems that can happen when we talk to the API.
enum ApiErrorType {
  /// Device offline, DNS failure, connection refused or dropped.
  noInternet,

  /// The server did not connect/answer within the configured timeouts.
  timeout,

  /// The request was cancelled on purpose (e.g. the user left the screen).
  cancelled,

  /// HTTP 4xx: the request was wrong (e.g. a removed endpoint -> 404,
  /// too many requests -> 429).
  clientError,

  /// HTTP 5xx: the server failed.
  serverError,

  /// The response arrived but is not what we expected (invalid JSON,
  /// missing fields, `"status": "error"` ...).
  badResponse,

  /// The requested item does not exist (e.g. an unknown movie id).
  notFound,

  /// Anything else (including bugs in our own code).
  unknown,
}

/// ONE exception type for every API problem in the DATA layer.
///
/// Dio throws [DioException] with many sub-types. We translate them here,
/// once, so the rest of the data layer only deals with [ApiException].
/// Later, the repository converts an [ApiException] into a `Failure`
/// using [userMessage] - the UI never sees Dio.
///
/// Two audiences:
/// - [userMessage]: short, friendly, safe to show on screen.
/// - [message], [statusCode], [cause]: technical details for logs and
///   debugging. NEVER shown to the user.
class ApiException implements Exception {
  const ApiException(this.type, this.message, {this.statusCode, this.cause});

  /// Converts a [DioException] into an [ApiException].
  factory ApiException.fromDioException(DioException error) {
    // e.g. "GET https://.../list_movies.json?page=2" - says WHICH request failed.
    final request =
        '${error.requestOptions.method} ${error.requestOptions.uri}';

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          ApiErrorType.timeout,
          '${error.type.name} on $request',
          cause: error,
        );

      case DioExceptionType.connectionError:
        // Dio reports SocketException (no internet, DNS ...) as this type.
        return ApiException(
          ApiErrorType.noInternet,
          'Connection error on $request: ${error.error ?? error.message}',
          cause: error,
        );

      case DioExceptionType.badResponse:
        return ApiException.fromStatusCode(
          error.response?.statusCode,
          request: request,
          cause: error,
        );

      case DioExceptionType.cancel:
        return ApiException(
          ApiErrorType.cancelled,
          'Cancelled: $request',
          cause: error,
        );

      case DioExceptionType.badCertificate:
        return ApiException(
          ApiErrorType.unknown,
          'Invalid SSL certificate on $request',
          cause: error,
        );

      case DioExceptionType.unknown:
        // The body could not be decoded as JSON (e.g. an HTML page sent
        // with a JSON content type).
        if (error.error is FormatException) {
          return ApiException(
            ApiErrorType.badResponse,
            'Invalid JSON from $request: ${error.error}',
            statusCode: error.response?.statusCode,
            cause: error,
          );
        }
        return ApiException(
          ApiErrorType.unknown,
          'Unknown error on $request: ${error.error ?? error.message}',
          cause: error,
        );
    }
  }

  /// Chooses the error type from an HTTP status code (4xx / 5xx).
  factory ApiException.fromStatusCode(
    int? statusCode, {
    String? request,
    Object? cause,
  }) {
    final ApiErrorType type;
    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      type = ApiErrorType.clientError;
    } else if (statusCode != null && statusCode >= 500 && statusCode < 600) {
      type = ApiErrorType.serverError;
    } else {
      type = ApiErrorType.badResponse; // unexpected code (e.g. 3xx or none)
    }
    final code = statusCode == null ? 'No HTTP status' : 'HTTP $statusCode';
    return ApiException(
      type,
      request == null ? code : '$code for $request',
      statusCode: statusCode,
      cause: cause,
    );
  }

  /// Converts ANY error into an [ApiException]. Useful in a data source's
  /// `catch` block, where the error can come from Dio or from parsing.
  ///
  /// Only errors we can be sure about are classified. A [TypeError] is
  /// deliberately NOT called "bad response": models check value types in
  /// `fromJson()` instead of casting blindly, so a TypeError usually means
  /// a bug in our code. (The user sees the same generic message anyway.)
  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return ApiException.fromDioException(error);
    if (error is FormatException) {
      return ApiException(
        ApiErrorType.badResponse,
        'Invalid data: ${error.message}',
        cause: error,
      );
    }
    return ApiException(ApiErrorType.unknown, error.toString(), cause: error);
  }

  final ApiErrorType type;

  /// Technical details for debugging/logs. NOT shown to the user.
  final String message;

  /// HTTP status code, when there was a response.
  final int? statusCode;

  /// The original error (e.g. the [DioException], which itself holds the
  /// SocketException, the response and the stack trace). For debugging.
  final Object? cause;

  /// Short, friendly text that is safe to show in the UI.
  String get userMessage => switch (type) {
    ApiErrorType.noInternet =>
      'No internet connection. Please check your network and try again.',
    ApiErrorType.timeout =>
      'The server is taking too long to respond. Please try again.',
    ApiErrorType.notFound => 'This movie could not be found.',
    ApiErrorType.cancelled => 'The request was cancelled.',
    ApiErrorType.clientError ||
    ApiErrorType.serverError ||
    ApiErrorType.badResponse ||
    ApiErrorType.unknown => 'Something went wrong. Please try again later.',
  };

  @override
  String toString() =>
      'ApiException(${type.name}'
      '${statusCode == null ? '' : ', $statusCode'}): $message';
}
