import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/editor/editor_shell.dart';

void main() {
  runApp(const ProviderScope(child: OpenCaptionsApp()));
}

class OpenCaptionsApp extends StatelessWidget {
  const OpenCaptionsApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Warm film-grading studio palette (Impeccable + Taste Skill aligned).
    const canvas = Color(0xFF12100E);
    const surface = Color(0xFF1B1815);
    const surfaceRaised = Color(0xFF231F1B);
    const ink = Color(0xFFF3EFEA);
    const muted = Color(0xFFB0A69B);
    const accent = Color(0xFFE85D04);

    final scheme = const ColorScheme.dark(
      primary: accent,
      onPrimary: Color(0xFF160900),
      secondary: Color(0xFFFFD166),
      onSecondary: Color(0xFF1B1400),
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerHighest: surfaceRaised,
      outline: Color(0x28F3EFEA),
    );

    return MaterialApp(
      title: 'OpenCaptions',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: canvas,
        cardColor: surface,
        dividerColor: const Color(0x1FF3EFEA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF161310),
          foregroundColor: ink,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF161310),
          indicatorColor: accent.withValues(alpha: 0.22),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      home: const EditorShell(),
    );
  }
}
