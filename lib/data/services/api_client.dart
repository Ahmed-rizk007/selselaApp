import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/config.dart';

/// خطأ من السيرفر أو من الاتصال، ورسالته عربية جاهزة للعرض.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// عميل HTTP بسيط للباك إند باستخدام `dart:io` مباشرة،
/// من غير أي حزم خارجية.
///
/// كل الطلبات JSON، والتوكن بيتبعت في هيدر `Authorization: Bearer`.
/// أي فشل (سيرفر واقع، مهلة، رد خطأ) بيتحول لـ[ApiException]
/// برسالة عربية — رسالة السيرفر نفسه لو بعت واحدة.
class ApiClient {
  ApiClient({String baseUrl = apiBaseUrl})
      : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  final String _baseUrl;

  static const Duration _timeout = Duration(seconds: 25);

  Future<Map<String, dynamic>> get(String path, {String? token}) =>
      _request('GET', path, token: token);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) =>
      _request('POST', path, body: body, token: token);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = _timeout;
    try {
      final Uri uri = Uri.parse('$_baseUrl$path');
      final HttpClientRequest request = method == 'GET'
          ? await client.getUrl(uri).timeout(_timeout)
          : await client.postUrl(uri).timeout(_timeout);

      request.headers.contentType = ContentType.json;
      if (token != null && token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        request.write(jsonEncode(body));
      }

      final HttpClientResponse response =
          await request.close().timeout(_timeout);
      final String text =
          await response.transform(utf8.decoder).join().timeout(_timeout);

      Map<String, dynamic> data = <String, dynamic>{};
      if (text.trim().isNotEmpty) {
        final Object? decoded = jsonDecode(text);
        if (decoded is Map) {
          data = decoded.cast<String, dynamic>();
        }
      }

      if (response.statusCode >= 400) {
        final Object? serverError = data['error'];
        throw ApiException(
          serverError is String && serverError.isNotEmpty
              ? serverError
              : 'حصلت مشكلة في السيرفر (${response.statusCode})',
        );
      }
      return data;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException(
        'تعذّر الاتصال بالسيرفر. اتأكد إن الباك إند شغّال وإن الموبايل واللاب على نفس الشبكة.',
      );
    } on TimeoutException {
      throw const ApiException('السيرفر اتأخر في الرد. جرّب تاني.');
    } on HttpException {
      throw const ApiException('تعذّر الاتصال بالسيرفر.');
    } on FormatException {
      throw const ApiException('رد السيرفر مش مفهوم.');
    } finally {
      client.close(force: true);
    }
  }
}
