import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'screens/main_nav_screen.dart';
import 'screens/detail_screen.dart';
import 'screens/player_screen.dart';
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // INTEGRASI SUPABASE & FASTAPI BACKEND:
  // Inisialisasi Supabase Client untuk Flutter sebelum runApp.
  // Pastikan URL & Anon Key disimpan di .env via flutter_dotenv.
  //
  // await Supabase.initialize(
  //   url: 'https://xyzcompany.supabase.co',
  //   anonKey: 'eyJhbGciOi...',
  // );
  // =========================================================================

  runApp(const AnimeNusantaraApp());
}

class AnimeNusantaraApp extends StatefulWidget {
  const AnimeNusantaraApp({super.key});

  @override
  State<AnimeNusantaraApp> createState() => _AnimeNusantaraAppState();
}

class _AnimeNusantaraAppState extends State<AnimeNusantaraApp> {
  // Mode tema default: Dark Theme sesuai preferensi aplikasi streaming anime
  ThemeMode _themeMode = ThemeMode.dark;

  void toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AnimeNusantara',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,

      // Routing Berdasarkan PRD Sitemap 6 Halaman:
      initialRoute: '/',
      routes: {
        '/': (context) => MainNavScreen(onToggleTheme: toggleTheme, currentTheme: _themeMode),
        '/detail': (context) => const DetailScreen(),
        '/player': (context) => const PlayerScreen(),
      },
    );
  }
}