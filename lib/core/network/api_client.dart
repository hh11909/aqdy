import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';

class ApiClient {
  const ApiClient(
      this._dio,
      this._exceptionMapper,
      );

  final Dio _dio;
  final DioExceptionMapper _exceptionMapper;

  Future<Object?> get(
      String path, {
        Map<String, dynamic>? queryParameters,
      }) {
    return _execute(
          () => _dio.get<Object?>(
        path,
        queryParameters: queryParameters,
      ),
    );
  }

  Future<Object?> post(String path, {Object? data}) {
    return _execute(
          () => _dio.post<Object?>(path, data: data),
    );
  }

  Future<Object?> put(String path, {Object? data}) {
    return _execute(
          () => _dio.put<Object?>(path, data: data),
    );
  }

  Future<Object?> patch(String path, {Object? data}) {
    return _execute(
          () => _dio.patch<Object?>(path, data: data),
    );
  }

  Future<Object?> delete(String path, {Object? data}) {
    return _execute(
          () => _dio.delete<Object?>(path, data: data),
    );
  }

  Future<Object?> _execute(
      Future<Response<Object?>> Function() request,
      ) async {
    try {
      final response = await request();
      return response.data;
    } on DioException catch (error) {
      throw _exceptionMapper.map(error);
    }
  }
}
