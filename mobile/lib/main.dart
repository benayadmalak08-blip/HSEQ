import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/appearance.dart';
import 'core/auth.dart';
import 'core/brand.dart';
import 'core/push.dart';
import 'core/sync.dart';
import 'firebase_options.dart';
import 'l10n/strings.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase للإشعارات؛ لو فشل يبقى التطبيق يعمل بدون إشعارات
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('[FIREBASE] $e');
  }
  runApp(const HseqApp());
}

class HseqApp extends StatefulWidget {
  const HseqApp({super.key});

  @override
  State<HseqApp> createState() => _HseqAppState();
}

class _HseqAppState extends State<HseqApp> {
  bool _ready = false; // اللغة والمظهر والجلسة جاهزة
  bool _splashDone = false; // انتهت حركة البداية

  @override
  void initState() {
    super.initState();
    _start();
  }

  // تعمل في الخلفية أثناء حركة البداية
  Future<void> _start() async {
    await AppLang.instance.load();
    await AppAppearance.instance.load();
    await Auth.instance.restore();
    // إشعارات الهاتف: تسجيل الجهاز بعد الدخول وإلغاؤه بعد الخروج
    if (Firebase.apps.isNotEmpty) Push.instance.start();
    // المسودات والإرسال التلقائي عند عودة الاتصال (FR-23)
    Sync.instance.start();
    if (mounted) setState(() => _ready = true);
  }

  // نفس الثيم للفاتح والداكن، والفرق في الألوان فقط
  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.gold,
      brightness: b,
      primary: const Color(0xFFB69767),
      onPrimary: const Color(0xFF231702),
      secondary: Brand.gold,
      onSecondary: Brand.ink,
      surface: dark ? const Color(0xFF0B0B0D) : const Color(0xFFF4F5F7),
    );
    final base = ThemeData(
      brightness: b,
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor:
      dark ? const Color(0xFF0B0B0D) : const Color(0xFFF4F5F7),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
    // خط Tajawal، نفس خط لوحة الويب
    return base.copyWith(
      textTheme: GoogleFonts.tajawalTextTheme(base.textTheme),
    );
  }

  // أي شاشة تظهر الآن
  Widget _home() {
    if (!_splashDone) {
      return SplashScreen(
        key: const ValueKey('splash'),
        onFinished: () => setState(() => _splashDone = true),
      );
    }
    if (!_ready) {
      // الخادم بطيء: ننتظر على الخلفية الداكنة نفسها
      return const Scaffold(
        key: ValueKey('wait'),
        backgroundColor: Brand.ink,
        body: Center(
          child: CircularProgressIndicator(color: Brand.gold),
        ),
      );
    }

    final auth = Auth.instance;
    // مفتاح يتغيّر مع الحالة حتى تُفتح الشاشة الصحيحة من جديد
    final key = ValueKey('${auth.user?.id}-${auth.mustChangePassword}');
    if (!auth.loggedIn) return LoginScreen(key: key);
    if (auth.mustChangePassword) {
      return ChangePasswordScreen(key: key, forced: true);
    }
    return HomeShell(key: key);
  }

  @override
  Widget build(BuildContext context) {
    // تُعاد البناء عند تغيّر اللغة أو المظهر أو الدخول أو الخروج
    return ListenableBuilder(
      listenable: Listenable.merge(
          [AppLang.instance, AppAppearance.instance, Auth.instance]),
      builder: (context, _) {
        final lang = AppLang.instance;
        return MaterialApp(
          title: 'HSEQ',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: Push.messengerKey,
          navigatorKey: Push.navigatorKey,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: AppAppearance.instance.mode,
          locale: lang.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            child: _home(),
          ),
        );
      },
    );
  }
}