import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/core/network/api_exception.dart';

/// Unit tests: every Dio error type and status code -> the right
/// [ApiErrorType] and a friendly [ApiException.userMessage].
void main() {
  final request = RequestOptions(path: 'list_movies.json');

  DioException dioError(DioExceptionType type, {Object? error}) =>
      DioException(requestOptions: request, type: type, error: error);

  DioException badResponse(int statusCode) => DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: request, statusCode: statusCode),
  );

  group('timeouts', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.transformTimeout,
    ]) {
      test('${type.name} -> timeout', () {
        final e = ApiException.fromDioException(dioError(type));
        expect(e.type, ApiErrorType.timeout);
        expect(e.userMessage, contains('taking too long'));
      });
    }
  });

  test('connectionError (no internet / DNS) -> noInternet', () {
    final e = ApiException.fromDioException(
      dioError(DioExceptionType.connectionError, error: 'Failed host lookup'),
    );
    expect(e.type, ApiErrorType.noInternet);
    expect(e.userMessage, contains('No internet'));
  });

  group('HTTP status codes', () {
    test('404 -> clientError with the status code kept', () {
      final e = ApiException.fromDioException(badResponse(404));
      expect(e.type, ApiErrorType.clientError);
      expect(e.statusCode, 404);
    });

    test('400 and 429 -> clientError', () {
      expect(ApiException.fromStatusCode(400).type, ApiErrorType.clientError);
      expect(ApiException.fromStatusCode(429).type, ApiErrorType.clientError);
    });

    test('500 and 503 -> serverError', () {
      expect(
        ApiException.fromDioException(badResponse(500)).type,
        ApiErrorType.serverError,
      );
      expect(ApiException.fromStatusCode(503).type, ApiErrorType.serverError);
    });

    test('unexpected code or no code -> badResponse', () {
      expect(ApiException.fromStatusCode(302).type, ApiErrorType.badResponse);
      expect(ApiException.fromStatusCode(null).type, ApiErrorType.badResponse);
    });

    test('4xx/5xx show a generic message, never technical details', () {
      final e = ApiException.fromStatusCode(500);
      expect(e.userMessage, 'Something went wrong. Please try again later.');
      expect(e.userMessage, isNot(contains('500')));
    });
  });

  test('malformed JSON (FormatException inside Dio) -> badResponse', () {
    final e = ApiException.fromDioException(
      dioError(
        DioExceptionType.unknown,
        error: const FormatException('Unexpected character'),
      ),
    );
    expect(e.type, ApiErrorType.badResponse);
  });

  test('cancel, badCertificate and other unknown errors', () {
    expect(
      ApiException.fromDioException(dioError(DioExceptionType.cancel)).type,
      ApiErrorType.cancelled,
    );
    expect(
      ApiException.fromDioException(
        dioError(DioExceptionType.badCertificate),
      ).type,
      ApiErrorType.unknown,
    );
    expect(
      ApiException.fromDioException(
        dioError(DioExceptionType.unknown, error: StateError('?')),
      ).type,
      ApiErrorType.unknown,
    );
  });

  group('ApiException.from (any error)', () {
    test('keeps an ApiException as it is', () {
      const original = ApiException(ApiErrorType.notFound, 'id 0');
      expect(identical(ApiException.from(original), original), isTrue);
    });

    test('converts DioException', () {
      expect(
        ApiException.from(dioError(DioExceptionType.receiveTimeout)).type,
        ApiErrorType.timeout,
      );
    });

    test('FormatException (invalid data) -> badResponse', () {
      expect(
        ApiException.from(const FormatException('bad')).type,
        ApiErrorType.badResponse,
      );
    });

    test('TypeError is NOT called a bad response (likely our bug)', () {
      TypeError? typeError;
      try {
        // A wrong cast somewhere in our own code.
        (<String, dynamic>{} as dynamic) as List;
      } on TypeError catch (e) {
        typeError = e;
      }
      final e = ApiException.from(typeError!);
      expect(e.type, ApiErrorType.unknown);
      expect(identical(e.cause, typeError), isTrue);
    });

    test('anything else -> unknown', () {
      expect(ApiException.from(Exception('?')).type, ApiErrorType.unknown);
      expect(ApiException.from(StateError('?')).type, ApiErrorType.unknown);
    });
  });

  group('technical details vs. user message', () {
    test('429 Too Many Requests -> clientError, keeps code and request', () {
      final dioError = badResponse(429);
      final e = ApiException.fromDioException(dioError);
      expect(e.type, ApiErrorType.clientError);
      expect(e.statusCode, 429);
      expect(e.message, contains('HTTP 429'));
      expect(e.message, contains('GET'));
      expect(e.message, contains('list_movies.json'));
      expect(identical(e.cause, dioError), isTrue); // original kept
    });

    test('connection error keeps the low-level reason for debugging', () {
      final e = ApiException.fromDioException(
        dioError(
          DioExceptionType.connectionError,
          error: 'SocketException: Failed host lookup',
        ),
      );
      expect(e.message, contains('Failed host lookup'));
      expect(e.message, contains('list_movies.json'));
      expect(e.cause, isA<DioException>());
    });

    test('no status code -> readable message, not "HTTP null"', () {
      final e = ApiException.fromStatusCode(null);
      expect(e.message, 'No HTTP status');
    });

    test('userMessage never leaks technical details, for every type', () {
      for (final type in ApiErrorType.values) {
        final e = ApiException(
          type,
          'GET https://secret.test/x?q=1 SocketException',
          statusCode: 503,
        );
        expect(e.userMessage, isNot(contains('http')), reason: type.name);
        expect(e.userMessage, isNot(contains('Socket')), reason: type.name);
        expect(e.userMessage, isNot(contains('503')), reason: type.name);
        expect(e.userMessage, isNotEmpty, reason: type.name);
      }
    });
  });

  test('notFound has its own friendly message', () {
    const e = ApiException(ApiErrorType.notFound, 'No movie with id 0');
    expect(e.userMessage, 'This movie could not be found.');
  });
}
