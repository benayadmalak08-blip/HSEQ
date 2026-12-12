import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المظهر: داكن (الافتراضي، هوية HSEQ) أو فاتح أو حسب إعدادات الهاتف. يُحفظ في الهاتف.
/// ملاحظة: شاشات البداية والدخول وتغيير كلمة المرور داكنة دائمًا (هوية).
class AppAppearance extends ChangeNotifier {
  AppAppearance._();
  static final AppAppearance instance = AppAppearance._();

  static const _prefKey = 'hseq_theme';
  ThemeMode _mode = ThemeMode.dark;

  ThemeMode get mode => _mode;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _mode = switch (prefs.getString(_prefKey)) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> set(ThemeMode m) async {
    if (m == _mode) return;
    _mode = m;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, m.name);
    notifyListeners();
  }
}

/// ألوان الشاشات الداخلية حسب المظهر الحالي: Pal.of(context)
class Pal {
  final bool dark;
  final Color bg; // الخلفية
  final Color surface; // البطاقات
  final Color border; // حدود البطاقات
  final Color goldBorder; // حدّ ذهبي خفيف
  final Color text; // النص الأساسي
  final Color muted; // النص الثانوي والأيقونات
  final Color gold; // الذهبي للنص والأيقونات
  final Color navBg; // خلفية الشريط السفلي

  const Pal._({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.border,
    required this.goldBorder,
    required this.text,
    required this.muted,
    required this.gold,
    required this.navBg,
  });

  static const _dark = Pal._(
    dark: true,
    bg: Color(0xFF0B0B0D),
    surface: Color(0x0BFFFFFF), // أبيض 4.5%
    border: Color(0x14FFFFFF), // أبيض 8%
    goldBorder: Color(0x38CF9D4E), // ذهبي 22%
    text: Color(0xFFECEEF2),
    muted: Color(0xFF9A9CA4),
    gold: Color(0xFFCF9D4E),
    navBg: Color(0xF0141519),
  );

  static const _light = Pal._(
    dark: false,
    bg: Color(0xFFF4F5F7),
    surface: Colors.white,
    border: Color(0xFFE5E7EB),
    goldBorder: Color(0x59CF9D4E), // ذهبي 35%
    text: Color(0xFF15171C),
    muted: Color(0xFF6B7280),
    gold: Color(0xFFA9792F), // ذهبي أغمق ليُقرأ على الأبيض
    navBg: Color(0xF5FFFFFF),
  );

  static Pal of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}