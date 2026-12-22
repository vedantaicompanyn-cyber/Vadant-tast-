import 'package:shared_preferences/shared_preferences.dart';

/// Gemini key phone me save hoti hai, APK ke andar nahi jaati.
class ApiKey {
  static String value = const String.fromEnvironment('GEMINI_API_KEY');

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = p.getString('geminiKey') ?? '';
      if (saved.isNotEmpty) value = saved;
    } catch (_) {}
  }

  static Future<void> save(String key) async {
    value = key.trim();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('geminiKey', value);
    } catch (_) {}
  }
}
