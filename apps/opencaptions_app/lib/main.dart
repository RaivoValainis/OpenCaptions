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
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF38BDF8),
      brightness: Brightness.dark,
      surface: const Color(0xFF0B0F19),
    );

    return MaterialApp(
      title: 'OpenCaptions',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFF070A12),
        cardColor: const Color(0xFF111827),
      ),
      home: const EditorShell(),
    );
  }
}
