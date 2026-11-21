import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:movie/core/network/api_constants.dart';

/// Builds the ONE configured [Dio] instance the app uses for HTTP.
///
/// Dio is the HTTP client: it sends requests and decodes JSON responses.
/// Retrofit (Phase 4) will generate the API service on top of this Dio, so
/// every request automatically gets the base URL, timeouts and logging.
///
/// Created once in `AppDependencies` (later), never inside widgets.
class DioFactory {
  DioFactory._();

  /// [baseUrl] and [enableLogging] have production defaults; tests pass
  /// their own values.
  ///
  /// Logging defaults to [kDebugMode]: requests are printed while you
  /// develop, and NOTHING is printed in a release build.
  static Dio create({
    String baseUrl = ApiConstants.baseUrl,
    bool enableLogging = kDebugMode,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        responseType: ResponseType.json, // decode JSON into Map/List for us
        headers: {Headers.acceptHeader: Headers.jsonContentType},
      ),
    );

    if (enableLogging) {
      dio.interceptors.add(
        LogInterceptor(
          // Request line + status code are enough. YTS responses are large
          // (torrent lists), so printing bodies would flood the console.
          requestHeader: false,
          responseHeader: false,
          requestBody: false,
          responseBody: false,
          error: true,
          logPrint: (line) => debugPrint(line.toString()),
        ),
      );
    }

    return dio;
  }
}
