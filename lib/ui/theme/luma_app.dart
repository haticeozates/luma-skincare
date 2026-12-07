import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luma_flutter/ui/ui.dart';

class LumaApp extends StatelessWidget {
  const LumaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: rose,
      brightness: Brightness.light,
      surface: cream,
      primary: const Color(0xFF9D6470),
      secondary: const Color(0xFF718A78),
    );

    // K8: the platform font (San Francisco on iOS). The Outfit font was never
    // bundled and runtime font downloads are off, so it only produced start-up
    // errors and fell back to this font anyway.
    final baseTextTheme = ThemeData(useMaterial3: true).textTheme;

    return MaterialApp(
      title: 'Luma',
      debugShowCheckedModeBanner: false,
      // K8.1: Turkish system texts (date picker, back buttons). The
      // localizations ship with the Flutter SDK; nothing is downloaded.
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: cream,
        // Light pages: dark status-bar clock and icons stay readable.
        appBarTheme: const AppBarTheme(
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          foregroundColor: ink,
        ),
        textTheme: baseTextTheme.copyWith(
          headlineLarge: baseTextTheme.headlineLarge?.copyWith(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: ink,
            letterSpacing: 0,
          ),
          headlineMedium: baseTextTheme.headlineMedium?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ink,
            letterSpacing: 0,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: ink,
            letterSpacing: 0,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: ink,
            letterSpacing: 0,
          ),
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            fontSize: 15,
            color: ink,
            height: 1.4,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: muted,
            height: 1.4,
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Color(0xFFF0E5DF)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE8DCD6)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE8DCD6)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFB9828D)),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          side: const BorderSide(color: Color(0xFFE8DCD6)),
          selectedColor: rose.withValues(alpha: .55),
          backgroundColor: Colors.white,
          labelStyle: const TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 72,
          backgroundColor: const Color(0xFFFFEEF2),
          indicatorColor: rose.withValues(alpha: .62),
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w900
                  : FontWeight.w700,
              color: ink,
            ),
          ),
        ),
      ),
      home: const LumaHome(),
    );
  }
}
