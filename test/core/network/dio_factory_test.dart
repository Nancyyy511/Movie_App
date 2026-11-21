import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/core/network/api_constants.dart';
import 'package:movie/core/network/api_exception.dart';
import 'package:movie/core/network/dio_factory.dart';

import '../../helpers/fake_http_adapter.dart';

/// Tests the Dio configuration, then sends requests through the REAL Dio
/// pipeline to a fake server to see which errors come out.
void main() {
  group('configuration', () {
    test('uses the base URL and timeouts from ApiConstants', () {
      final dio = DioFactory.create(enableLogging: false);
      expect(dio.options.baseUrl, ApiConstants.baseUrl);
      expect(dio.options.baseUrl, endsWith('/'));
      expect(dio.options.connectTimeout, ApiConstants.connectTimeout);
      expect(dio.options.receiveTimeout, ApiConstants.receiveTimeout);
    });

    test('base URL can be overridden in one place', () {
      final dio = DioFactory.create(
        baseUrl: 'https://example.test/api/v2/',
        enableLogging: false,
      );
      expect(dio.options.baseUrl, 'https://example.test/api/v2/');
    });

    test('logging interceptor only when enabled', () {
      bool hasLogger(Dio dio) =>
          dio.interceptors.any((i) => i is LogInterceptor);
      expect(hasLogger(DioFactory.create(enableLogging: true)), isTrue);
      expect(hasLogger(DioFactory.create(enableLogging: false)), isFalse);
    });
  });

  group('real Dio pipeline with a fake server', () {
    /// Sends GET list_movies.json and returns the error as ApiException.
    Future<ApiException> errorFor(FakeHttpAdapter adapter) async {
      final dio = DioFactory.create(enableLogging: false)
        ..httpClientAdapter = adapter;
      try {
        await dio.get<dynamic>(ApiConstants.listMovies);
      } on DioException catch (e) {
        return ApiException.fromDioException(e);
      }
      fail('Expected the request to fail');
    }

    test('valid JSON is decoded into a Map, URL is base + endpoint', () async {
      final adapter = FakeHttpAdapter.respond('{"status":"ok"}', 200);
      final dio = DioFactory.create(enableLogging: false)
        ..httpClientAdapter = adapter;

      final response = await dio.get<dynamic>(ApiConstants.listMovies);

      expect(response.data, isA<Map<String, dynamic>>());
      expect(
        adapter.lastRequest!.uri.toString(),
        '${ApiConstants.baseUrl}${ApiConstants.listMovies}',
      );
    });

    test('HTML 404 page (removed endpoint) -> clientError 404', () async {
      final e = await errorFor(
        FakeHttpAdapter.respond(
          '<html>Not Found</html>',
          404,
          contentType: 'text/html',
        ),
      );
      expect(e.type, ApiErrorType.clientError);
      expect(e.statusCode, 404);
    });

    test('HTTP 500 -> serverError', () async {
      final e = await errorFor(FakeHttpAdapter.respond('{}', 500));
      expect(e.type, ApiErrorType.serverError);
      expect(e.statusCode, 500);
    });

    test('broken JSON with status 200 -> badResponse', () async {
      final e = await errorFor(FakeHttpAdapter.respond('{"status": "ok"', 200));
      expect(e.type, ApiErrorType.badResponse);
    });

    test('connection error from the adapter -> noInternet', () async {
      final e = await errorFor(
        FakeHttpAdapter.fail(
          DioException.connectionError(
            requestOptions: RequestOptions(),
            reason: 'Failed host lookup',
          ),
        ),
      );
      expect(e.type, ApiErrorType.noInternet);
    });
  });
}
