import 'package:shared_preferences/shared_preferences.dart';

class AuthStore {
  static Future<void> save(Map data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', '${data['token'] ?? ''}');
    await prefs.setString('name', '${data['name'] ?? ''}');
    await prefs.setString('role', '${data['role'] ?? ''}');
  }

  static Future<String?> token() async =>
      (await SharedPreferences.getInstance()).getString('token');

  static Future<String?> role() async =>
      (await SharedPreferences.getInstance()).getString('role');

  static Future<bool> hasRole(Iterable<String> roles) async =>
      roles.contains(await role());

  static Future<void> clear() async =>
      (await SharedPreferences.getInstance()).clear();
}
