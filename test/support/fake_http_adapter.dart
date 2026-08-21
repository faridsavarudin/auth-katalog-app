import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Canned response returned by [FakeHttpAdapter].
class FakeResponse {
  const FakeResponse(this.statusCode, this.body, {this.delay = Duration.zero});

  const FakeResponse.ok(Object body) : this(200, body);

  const FakeResponse.unauthorized()
    : this(401, const <String, dynamic>{'message': 'Token Expired!'});

  final int statusCode;
  final Object? body;

  /// Lets a test keep a request "in flight" long enough for other requests to
  /// pile up behind it — which is exactly what the single-flight test needs.
  final Duration delay;
}

typedef FakeResponder = FutureOr<FakeResponse> Function(RequestOptions options);

/// Immutable snapshot of a request as it left the client.
///
/// A snapshot is required rather than the live [RequestOptions]: the auth
/// interceptor replays the *same* options object after refreshing, so keeping a
/// reference would make the first attempt appear to carry the new token.
class RecordedRequest {
  RecordedRequest.from(RequestOptions options)
    : method = options.method.toUpperCase(),
      uri = options.uri,
      headers = Map<String, dynamic>.from(options.headers),
      data = options.data;

  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final Object? data;

  String get path => uri.path;

  /// The bearer token this attempt was sent with, if any.
  String? get bearer {
    final header = headers['Authorization'];
    if (header is! String || !header.startsWith('Bearer ')) {
      return null;
    }
    return header.substring('Bearer '.length);
  }

  bool get hasAuthorizationHeader => headers.containsKey('Authorization');

  @override
  String toString() => '$method $uri (bearer: $bearer)';
}

/// A hand-rolled [HttpClientAdapter] used instead of a mocking package.
///
/// It is small enough to read in one sitting, it makes the assertion the test
/// really cares about ("how many times was /auth/refresh called?") a direct
/// property of the fake, and it removes any dependency on a mocking library's
/// request-matching semantics.
class FakeHttpAdapter implements HttpClientAdapter {
  final Map<String, FakeResponder> _routes = <String, FakeResponder>{};

  /// Every request that reached the transport, in order.
  final List<RecordedRequest> requests = <RecordedRequest>[];

  void onGet(String path, FakeResponder responder) =>
      _routes['GET $path'] = responder;

  void onPost(String path, FakeResponder responder) =>
      _routes['POST $path'] = responder;

  int callCount(String method, String path) => requestsFor(method, path).length;

  List<RecordedRequest> requestsFor(String method, String path) => requests
      .where(
        (RecordedRequest request) =>
            request.method == method.toUpperCase() && request.path == path,
      )
      .toList();

  static const Map<String, List<String>> _jsonHeaders = <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(RecordedRequest.from(options));

    final key = '${options.method.toUpperCase()} ${options.uri.path}';
    final responder = _routes[key];

    if (responder == null) {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{'message': 'No fake route for $key'}),
        404,
        headers: _jsonHeaders,
      );
    }

    final response = await responder(options);
    if (response.delay > Duration.zero) {
      await Future<void>.delayed(response.delay);
    }

    return ResponseBody.fromString(
      jsonEncode(response.body ?? const <String, dynamic>{}),
      response.statusCode,
      headers: _jsonHeaders,
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Reads the bearer token a live request is being sent with.
String? bearerOf(RequestOptions options) {
  final header = options.headers['Authorization'];
  if (header is! String || !header.startsWith('Bearer ')) {
    return null;
  }
  return header.substring('Bearer '.length);
}
