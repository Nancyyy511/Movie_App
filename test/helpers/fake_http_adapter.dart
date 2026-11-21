import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A fake "network" for Dio tests: no real internet is used.
///
/// Dio sends every request through an [HttpClientAdapter]. By replacing it
/// with this fake, a test decides exactly what the "server" answers, and
/// Dio still runs its real pipeline (status check, JSON decoding ...).
///
/// ```dart
/// final dio = DioFactory.create(enableLogging: false)
///   ..httpClientAdapter = FakeHttpAdapter.respond('{"a":1}', 200);
/// ```
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this._handler);

  /// Always answers with [body] and [statusCode].
  factory FakeHttpAdapter.respond(
    String body,
    int statusCode, {
    String contentType = Headers.jsonContentType,
  }) {
    return FakeHttpAdapter(
      (_) async => ResponseBody.fromString(
        body,
        statusCode,
        headers: {
          Headers.contentTypeHeader: [contentType],
        },
      ),
    );
  }

  /// Always fails with [error] (e.g. a simulated connection error).
  factory FakeHttpAdapter.fail(Object error) =>
      FakeHttpAdapter((_) async => throw error);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  /// The last request Dio sent (lets tests check the URL).
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastRequest = options;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}
