import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const bool restrictSignupToGmail = bool.fromEnvironment(
    'RESTRICT_SIGNUP_TO_GMAIL',
    defaultValue: false,
  );
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: false,
  );

  static const String oauthCallbackUrl = 'com.smartlocker.app://login-callback/';

  static bool isUnconfiguredValue(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty || trimmed.contains('<') || trimmed.contains('>');
  }

  static String cleanClientId(String raw) =>
      isUnconfiguredValue(raw) ? '' : raw.trim();

  static bool get hasSupabaseCredentials => isValidSupabaseCredentials(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

  static bool isValidSupabaseCredentials({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) {
    if (isUnconfiguredValue(supabaseUrl) || isUnconfiguredValue(supabaseAnonKey)) {
      return false;
    }
    final uri = Uri.tryParse(supabaseUrl.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  /// Validates runtime/release configuration so release builds never ship with
  /// mock data or placeholder backend/OAuth secrets.
  static String? validateConfiguration({
    required bool isReleaseMode,
    bool? isWebOverride,
    TargetPlatform? platform,
    bool? useMockOverride,
    String? supabaseUrlOverride,
    String? supabaseAnonKeyOverride,
    String? googleWebClientIdOverride,
    String? googleIosClientIdOverride,
  }) {
    final effectiveMock = useMockOverride ?? useMock;
    if (isReleaseMode && effectiveMock) {
      return 'ไม่สามารถเปิดใช้งานโหมดสาธิตในเวอร์ชันใช้งานจริงได้ กรุณาตั้งค่าเซิร์ฟเวอร์จริงก่อนสร้างแอปพลิเคชัน';
    }
    if (effectiveMock) {
      return null;
    }

    final url = supabaseUrlOverride ?? supabaseUrl;
    final key = supabaseAnonKeyOverride ?? supabaseAnonKey;
    if (!isValidSupabaseCredentials(supabaseUrl: url, supabaseAnonKey: key)) {
      return 'กรุณากำหนดค่าเซิร์ฟเวอร์และคีย์เชื่อมต่อผ่านไฟล์ตั้งค่าเริ่มต้นก่อนเปิดใช้งานแอปพลิเคชัน';
    }

    final isWeb = isWebOverride ?? kIsWeb;
    final effectivePlatform = platform ?? defaultTargetPlatform;
    if (isReleaseMode && !isWeb && effectivePlatform == TargetPlatform.iOS) {
      final iosId = googleIosClientIdOverride ?? googleIosClientId;
      if (isUnconfiguredValue(iosId)) {
        return 'กรุณากำหนดค่ารหัสเชื่อมต่อบัญชีผู้ใช้สำหรับอุปกรณ์นี้ในไฟล์ตั้งค่าก่อนสร้างแอปพลิเคชัน';
      }
    }
    if (isReleaseMode) {
      final webId = googleWebClientIdOverride ?? googleWebClientId;
      if (webId.contains('<') || webId.contains('>')) {
        return 'กรุณากำหนดค่ารหัสเชื่อมต่อบัญชีผู้ใช้ในไฟล์ตั้งค่าเริ่มต้นให้สมบูรณ์ก่อนสร้างแอปพลิเคชัน';
      }
    }

    return null;
  }
}
