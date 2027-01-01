import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'store.dart';

/// A failure with a message that can be shown to the user.
class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;

  /// Null when the server could not be reached.
  final int? status;
  bool get offline => status == null;
  @override
  String toString() => message;
}

class Api {
  Api(this.server, [this.token]);

  final String server;
  final String? token;

  late final Dio _dio = Dio(
    BaseOptions(
      baseUrl: '$server/api/v1',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'Accept': 'application/json', 'User-Agent': 'FileFusion app (Android; Mobile)', if (token != null) 'Authorization': 'Bearer $token'},
    ),
  );

  Future<Json> post(String path, Object? body, {Duration? timeout}) => _run(
    () => _dio.post(
      path,
      data: body,
      options: Options(receiveTimeout: timeout),
    ),
  );

  Future<void> download(String uuid, String to, {void Function(double)? onProgress, CancelToken? cancel}) async {
    try {
      await _dio.download('/files/$uuid/download', to, cancelToken: cancel, onReceiveProgress: (got, total) => total > 0 ? onProgress?.call(got / total) : null);
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  /// Sends one piece of a file.
  Future<Json> uploadChunk(Upload upload, List<int> bytes, int offset, int chunk, int chunks) => post(
    '/app/upload',
    FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: 'chunk'),
      'name': upload.name,
      'id': upload.uuid,
      'uuid': upload.uuid,
      'chunk': chunk,
      'chunks': chunks,
      'offset': offset,
      'is_hidden': upload.hidden ? 1 : 0,
    }),
    // After the last piece the server encrypts the whole file
    timeout: const Duration(minutes: 10),
  );

  Future<Json> _run(Future<Response<dynamic>> Function() request) async {
    try {
      final data = (await request()).data;
      if (data is! Json) throw ApiException('This does not look like a FileFusion server.', status: 200);
      return data;
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  ApiException _error(DioException e) {
    final response = e.response;
    if (response == null) {
      if (kDebugMode) debugPrint('Request failed: ${e.type} ${e.error}');
      return ApiException(e.error is HandshakeException ? "The server's security certificate is not valid." : 'No connection to the server.');
    }
    final data = response.data;
    String? message;
    if (data is Map) {
      final errors = data['errors'];
      message = errors is Map && errors.isNotEmpty ? (errors.values.first as List).first.toString() : data['message']?.toString();
    }
    return ApiException(switch (response.statusCode) {
      429 when message == null || message.contains('Attempts') => 'Too many tries. Please wait a minute.',
      404 when message == null || message.contains('route') => 'This server does not support the app yet. It needs the latest FileFusion update.',
      _ => message ?? 'The server had a problem (${response.statusCode}).',
    }, status: response.statusCode);
  }
}
