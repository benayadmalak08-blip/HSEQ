import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/auth.dart';
import 'l10n/strings.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HseqApp());
}

// ألوان النموذج
const _navy = Color(0xFF132643);
const _gold = Color(0xFFD4A64A);

class HseqApp extends StatefulWidget {
  const HseqApp({super.key});

  @override
  State<HseqApp> createState() => _HseqAppState();
}

class _HseqAppState extends State<HseqApp> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  // قراءة اللغة واستعادة الجلسة قبل عرض أي شاشة
  Future<void> _start() async {
    await AppLang.instance.load();
    await Auth.instance.restore();
    if (mounted) setState(() => _ready = true);
  }

  ThemeData _theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _navy,
      primary: _navy,
      secondary: _gold,
      onSecondary: Colors.black,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: _gold.withValues(alpha: 0.25),
      ),
    );
  }

  // أي شاشة تظهر الآن
  Widget _home() {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final auth = Auth.instance;
    if (!auth.loggedIn) return const LoginScreen();
    if (auth.mustChangePassword) {
      return const ChangePasswordScreen(forced: true);
    }
    return const HomeShell();
  }

  @override
  Widget build(BuildContext context) {
    // تُعاد البناء عند تغيّر اللغة أو الدخول أو الخروج
    return ListenableBuilder(
      listenable: Listenable.merge([AppLang.instance, Auth.instance]),
      builder: (context, _) {
        final lang = AppLang.instance;
        return MaterialApp(
          title: 'HSEQ',
          debugShowCheckedModeBanner: false,
          theme: _theme(),
          locale: lang.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: KeyedSubtree(
            // مفتاح يتغيّر مع الحالة حتى تُفتح الشاشة الصحيحة من جديد
            key: ValueKey(
              '${Auth.instance.user?.id}-${Auth.instance.mustChangePassword}',
            ),
            child: _home(),
          ),
        );
      },
    );
  }
}