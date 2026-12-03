import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Api {
  static final base = kIsWeb ? '/api' : 'http://localhost:8082';

  static Future<Map<String, String>> _h() async {
    final t = (await SharedPreferences.getInstance()).getString('token') ?? '';
    return {'Content-Type': 'application/json', 'Authorization': 'Bearer $t'};
  }

  static dynamic _handle(http.Response r) {
    final body = utf8.decode(r.bodyBytes).trim();
    dynamic data;
    try {
      data = body.isEmpty ? null : jsonDecode(body);
    } on FormatException {
      if (r.statusCode == 404) {
        throw 'Không tìm thấy API (${r.request?.url.path ?? ''}). Hãy khởi động lại backend.';
      }
      if (r.statusCode >= 400) {
        throw 'Máy chủ trả lỗi HTTP ${r.statusCode}: ${body.isEmpty ? 'không có nội dung' : body}';
      }
      throw 'Phản hồi máy chủ không đúng định dạng JSON';
    }
    if (r.statusCode >= 400) {
      throw (data is Map ? data['error'] : null) ?? 'Có lỗi xảy ra (HTTP ${r.statusCode})';
    }
    return data;
  }

  static Future<dynamic> get(String p) async =>
      _handle(await http.get(Uri.parse('$base$p'), headers: await _h()));
  static Future<dynamic> post(String p, Map b) async => _handle(
      await http.post(Uri.parse('$base$p'), headers: await _h(), body: jsonEncode(b)));
  static Future<dynamic> put(String p, Map b) async => _handle(
      await http.put(Uri.parse('$base$p'), headers: await _h(), body: jsonEncode(b)));
  static Future<dynamic> delete(String p, [Map? body]) async => _handle(
      await http.delete(Uri.parse('$base$p'), headers: await _h(),
          body: body == null ? null : jsonEncode(body)));
}