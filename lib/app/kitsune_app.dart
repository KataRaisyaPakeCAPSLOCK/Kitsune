import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/config/supabase_config.dart';
import '../core/services/kitsune_services.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/kitsune_mark.dart';
import '../features/auth/data/auth_service.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/detail/data/comment_repository.dart';
import '../features/explore/data/anizen_api.dart';
import '../features/explore/presentation/explore_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/library/data/library_repository.dart';
import '../features/library/presentation/library_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/schedule/presentation/schedule_screen.dart';

class KitsuneApp extends StatefulWidget {
  const KitsuneApp({super.key, this.api, this.auth, this.library});

  final AnizenApi? api;
  final KitsuneAuth? auth;
  final LibraryRepository? library;

  @override
  State<KitsuneApp> createState() => _KitsuneAppState();
}

class _KitsuneAppState extends State<KitsuneApp> {
  late final KitsuneServices? _services = _buildServices();

  /// Supabase is the only supported backend. The injection parameters exist so
  /// widget tests can supply in-memory doubles; production never falls back to
  /// a demo account.
  KitsuneServices? _buildServices() {
    final auth = widget.auth;
    final library = widget.library;
    if (auth != null && library != null) {
      return KitsuneServices(auth: auth, library: library);
    }
    if (!SupabaseConfig.isConfigured) return null;
    return KitsuneServices(
      auth: SupabaseAuth(),
      library: SupabaseLibraryRepository(),
      comments: SupabaseCommentRepository(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    if (services == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Kitsune',
        theme: AppTheme.dark,
        home: const _MissingConfigScreen(),
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kitsune',
      theme: AppTheme.dark,
      builder: (context, child) => KitsuneScope(
        services: services,
        child: child ?? const SizedBox.shrink(),
      ),
      routes: {
        '/explore': (_) => ExploreScreen(api: widget.api),
        '/library': (_) => LibraryScreen(api: widget.api),
        '/library/downloads': (context) {
          final user = KitsuneScope.maybeOf(context)?.auth.currentUser;
          return _AppShell(
            initialIndex: 3,
            libraryInitialTab: 2,
            user: user,
            username: user?.username ?? '',
            api: widget.api,
          );
        },
        '/profile': (context) {
          final user = KitsuneScope.maybeOf(context)?.auth.currentUser;
          return ProfileScreen(
            user: user,
            username: user?.username ?? '',
          );
        },
      },
      home: _StartupGate(api: widget.api, auth: services.auth),
    );
  }
}

/// Shown when the app was built without Supabase credentials.
class _MissingConfigScreen extends StatelessWidget {
  const _MissingConfigScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('missing-config-screen'),
        backgroundColor: const Color(0xFF0D0B13),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const KitsuneMark(size: 84),
                    const SizedBox(height: 22),
                    const Text(
                      'Supabase belum dikonfigurasi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Kitsune membutuhkan SUPABASE_URL dan SUPABASE_ANON_KEY. '
                      'Jalankan aplikasi dengan file kredensial lokal:',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFA69BAF),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D1726),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF31293A)),
                      ),
                      child: const SelectableText(
                        'flutter run -d chrome \\\n'
                        '  --dart-define-from-file=supabase/credentials.json',
                        style: TextStyle(
                          color: Color(0xFFF178A7),
                          fontSize: 12,
                          height: 1.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Buat file supabase/credentials.json dari '
                      'supabase/credentials.example.json, lalu jalankan ulang.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFA69BAF),
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _StartupGate extends StatefulWidget {
  const _StartupGate({required this.auth, this.api});

  final AnizenApi? api;
  final KitsuneAuth auth;

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate>
    with TickerProviderStateMixin {
  KitsuneUser? _user;
  bool _restoringSession = true;
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..forward();
  late final AnimationController _waveMotion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7600),
  )..repeat(reverse: true);
  late final Animation<double> _waves = CurvedAnimation(
    parent: _waveMotion,
    curve: Curves.easeInOutSine,
  );
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _waveMotion.stop();
        setState(() => _finished = true);
      }
    });
  }

  Future<void> _restoreSession() async {
    KitsuneUser? user;
    try {
      user = await widget.auth.restore();
    } catch (_) {
      user = null;
    }
    if (!mounted) return;
    if (user != null) {
      KitsuneScope.maybeOf(context)?.preferences.syncFromAuth();
    }
    setState(() {
      _user = user;
      _restoringSession = false;
    });
  }

  void _skipSplash() {
    if (_restoringSession || _finished) return;
    _intro.stop();
    _waveMotion.stop();
    setState(() => _finished = true);
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (!mounted) return;
    setState(() => _user = null);
  }

  @override
  void dispose() {
    _intro.dispose();
    _waveMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_finished || _restoringSession) {
      return _StartupSplash(
        animation: _intro,
        waves: _waves,
        onTap: _skipSplash,
      );
    }
    final user = _user;
    if (user == null) {
      return AuthScreen(
        auth: widget.auth,
        onAuthenticated: (authenticated) {
          KitsuneScope.maybeOf(context)?.preferences.syncFromAuth();
          setState(() => _user = authenticated);
        },
      );
    }
    return _AppShell(
      user: user,
      username: user.username,
      api: widget.api,
      onLogout: _signOut,
      onUserChanged: (next) => setState(() => _user = next),
    );
  }
}

class _StartupSplash extends StatelessWidget {
  const _StartupSplash({
    required this.animation,
    required this.waves,
    this.onTap,
  });

  final Animation<double> animation;
  final Animation<double> waves;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Scaffold(
          backgroundColor: const Color(0xFF0D0B13),
          body: AnimatedBuilder(
            animation: Listenable.merge([animation, waves]),
            builder: (context, _) => Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _OceanWavePainter(waves.value),
                ),
                Center(
                  child: Transform.translate(
                    offset: Offset(0, math.sin(waves.value * math.pi * 2) * 5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: .72 + (animation.value * .28),
                          child: const _AnimatedBrandMark(),
                        ),
                        const SizedBox(height: 18),
                        Opacity(
                          opacity:
                              ((animation.value - .25) / .5).clamp(0.0, 1.0),
                          child: const Text(
                            'KITSUNE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Opacity(
                          opacity:
                              ((animation.value - .4) / .4).clamp(0.0, 1.0),
                          child: const Text(
                            'Dunia anime, dalam satu tempat',
                            style: TextStyle(
                              color: Color(0xFFA69BAF),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AnimatedBrandMark extends StatelessWidget {
  const _AnimatedBrandMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF178A7).withValues(alpha: .35),
              blurRadius: 34,
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            'assets/images/kitsune_fox.png',
            fit: BoxFit.cover,
          ),
        ),
      );
}

class _OceanWavePainter extends CustomPainter {
  const _OceanWavePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = progress * 2 * 3.14159;
    for (var layer = 0; layer < 3; layer++) {
      final baseY = size.height * (.72 + layer * .075);
      final path = Path()..moveTo(0, baseY);
      for (var x = 0.0; x <= size.width; x += 8) {
        final wave = 20 + layer * 8;
        final y = baseY +
            wave * math.sin((x / size.width * 2 * 3.14159) + phase + layer);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = [
            const Color(0xFF45305D).withValues(alpha: .32),
            const Color(0xFF874C83).withValues(alpha: .3),
            const Color(0xFF426C91).withValues(alpha: .36),
          ][layer],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OceanWavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _AppShell extends StatefulWidget {
  const _AppShell({
    this.initialIndex = 0,
    this.libraryInitialTab = 0,
    this.username = '',
    this.user,
    this.onLogout,
    this.onUserChanged,
    this.api,
  });

  final int initialIndex;
  final int libraryInitialTab;
  final String username;
  final KitsuneUser? user;
  final VoidCallback? onLogout;
  final ValueChanged<KitsuneUser>? onUserChanged;
  final AnizenApi? api;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  late int _selectedIndex = widget.initialIndex;
  late int _libraryTab = widget.libraryInitialTab;
  int _homeRefresh = 0;
  int _profileRefresh = 0;

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 0) _homeRefresh++;
      if (index == 4) _profileRefresh++;
    });
  }

  void _openDownloads() {
    setState(() {
      _libraryTab = 2;
      _selectedIndex = 3;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TweenAnimationBuilder<double>(
          key: ValueKey('tab-transition-$_selectedIndex'),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          builder: (context, progress, child) => Opacity(
            opacity: progress,
            child: Transform.translate(
              offset: Offset(0, 12 * (1 - progress)),
              child: child,
            ),
          ),
          child: IndexedStack(
            index: _selectedIndex,
            children: [
              HomeScreen(
                username: widget.user?.username ?? widget.username,
                api: widget.api,
                reloadToken: _homeRefresh,
                onExplore: () => _selectTab(1),
                onProfile: () => _selectTab(4),
              ),
              ExploreScreen(
                api: widget.api,
                onBack: () => _selectTab(0),
              ),
              ScheduleScreen(api: widget.api),
              LibraryScreen(initialTab: _libraryTab, api: widget.api),
              ProfileScreen(
                  user: widget.user,
                  username: widget.user?.username ?? widget.username,
                  reloadToken: _profileRefresh,
                  onUserChanged: widget.onUserChanged,
                  onOpenDownloads: _openDownloads,
                  onLogout: widget.onLogout),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Container(
            height: 66,
            decoration: BoxDecoration(
              color: const Color(0xFF211A2D),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  alignment: Alignment(-1 + (_selectedIndex * .5), 0),
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutBack,
                  child: FractionallySizedBox(
                    widthFactor: .2,
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF178A7).withValues(alpha: .13),
                          borderRadius: BorderRadius.circular(19),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(children: [
                  _navItem(0, Icons.home_rounded, 'Beranda'),
                  _navItem(1, Icons.search_rounded, 'Jelajah'),
                  _navItem(2, Icons.calendar_month_outlined, 'Jadwal'),
                  _navItem(3, Icons.bookmark_border_rounded, 'Koleksi'),
                  _navItem(4, Icons.person_outline_rounded, 'Profil'),
                ]),
              ],
            ),
          ),
        ),
      );

  Widget _navItem(int index, IconData icon, String label) {
    final selected = _selectedIndex == index;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => _selectTab(index),
          borderRadius: BorderRadius.circular(18),
          splashColor: const Color(0xFFF178A7).withValues(alpha: .24),
          highlightColor: const Color(0xFFF178A7).withValues(alpha: .08),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(icon,
                    size: 21,
                    color: selected
                        ? const Color(0xFFF178A7)
                        : const Color(0xFFA59AAF)),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFFF178A7)
                      : const Color(0xFFA59AAF),
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                child: Text(label),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
