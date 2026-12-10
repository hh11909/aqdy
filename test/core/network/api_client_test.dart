import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/api_client.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late ApiClient client;
  late Future<ResponseBody> Function(RequestOptions options) handler;

  setUp(() {
    handler = (_) async => _jsonResponse({'ok': true});

    dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.httpClientAdapter = _FakeHttpClientAdapter(
          (options) => handler(options),
    );

    client = ApiClient(dio, const DioExceptionMapper());
  });

  tearDown(() {
    dio.close();
  });

  test('get returns decoded data and forwards query parameters', () async {
    late RequestOptions capturedOptions;

    handler = (options) async {
      capturedOptions = options;
      return _jsonResponse({'ok': true});
    };

    final result = await client.get(
      '/contracts',
      queryParameters: {'page': 1},
    );

    expect(result, {'ok': true});
    expect(capturedOptions.method, 'GET');
    expect(capturedOptions.path, '/contracts');
    expect(capturedOptions.queryParameters, {'page': 1});
  });

  test('post uses POST and returns decoded data', () async {
    late RequestOptions capturedOptions;

    handler = (options) async {
      capturedOptions = options;
      return _jsonResponse({'created': true});
    };

    final result = await client.post(
      '/items',
      data: {'name': 'Example'},
    );

    expect(result, {'created': true});
    expect(capturedOptions.method, 'POST');
  });

  test('put, patch, and delete use the correct HTTP methods', () async {
    final methods = <String>[];

    handler = (options) async {
      methods.add(options.method);
      return _jsonResponse({'ok': true});
    };

    await client.put('/items/1', data: {'name': 'Updated'});
    await client.patch('/items/1', data: {'name': 'Patched'});
    await client.delete('/items/1');

    expect(methods, ['PUT', 'PATCH', 'DELETE']);
  });

  test('maps bad responses to ServerException', () async {
    handler = (_) async => _jsonResponse(
      {'message': 'sensitive response content'},
      503,
    );

    await expectLater(
      client.get('/failure'),
      throwsA(
        isA<ServerException>().having(
              (error) => error.statusCode,
          'statusCode',
          503,
        ),
      ),
    );
  });

  test('maps connection errors to NetworkException', () async {
    handler = (options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    };

    await expectLater(
      client.get('/offline'),
      throwsA(isA<NetworkException>()),
    );
  });
}

ResponseBody _jsonResponse(
    Object? data, [
      int statusCode = 200,
    ]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

final class _FakeHttpClientAdapter implements HttpClientAdapter {
  const _FakeHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
      RequestOptions options,
      Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture,
      ) {
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}
