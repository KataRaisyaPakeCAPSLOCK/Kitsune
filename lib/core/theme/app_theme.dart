import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const background = Color(0xFF080A12);

  static final dark = ThemeData(
    useMaterial3: true,
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: background,
    colorScheme: const ColorScheme.dark(
      surface: Color(0xFF171626),
      primary: Color(0xFFF0789C),
      secondary: Color(0xFF8C5AB8),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _KitsunePageTransitionsBuilder(),
        TargetPlatform.iOS: _KitsunePageTransitionsBuilder(),
        TargetPlatform.windows: _KitsunePageTransitionsBuilder(),
        TargetPlatform.macOS: _KitsunePageTransitionsBuilder(),
        TargetPlatform.linux: _KitsunePageTransitionsBuilder(),
      },
    ),
    splashFactory: InkRipple.splashFactory,
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      showCloseIcon: true,
    ),
  );
}

class _KitsunePageTransitionsBuilder extends PageTransitionsBuilder {
  const _KitsunePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    const curve = Curves.easeOutCubic;
    final curved = CurvedAnimation(parent: animation, curve: curve);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(.035, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
