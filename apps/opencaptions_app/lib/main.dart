import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/editor/editor_shell.dart';
import 'features/editor/studio_tokens.dart';

void main() {
  runApp(const ProviderScope(child: OpenCaptionsApp()));
}

class OpenCaptionsApp extends StatelessWidget {
  const OpenCaptionsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const scheme = ColorScheme.dark(
      primary: StudioColors.accent,
      onPrimary: Color(0xFFFFFFFF),
      secondary: StudioColors.textPrimary,
      onSecondary: StudioColors.well,
      surface: StudioColors.panel,
      onSurface: StudioColors.textPrimary,
      onSurfaceVariant: StudioColors.textSecondary,
      surfaceContainerHighest: StudioColors.control,
      outline: StudioColors.border,
      outlineVariant: StudioColors.border,
    );

    return MaterialApp(
      title: 'OpenCaptions',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: StudioColors.well,
        cardColor: StudioColors.panel,
        dividerColor: StudioColors.border,
        dividerTheme: const DividerThemeData(
          color: StudioColors.border,
          thickness: 1,
          space: 1,
        ),
        tooltipTheme: TooltipThemeData(
          waitDuration: const Duration(milliseconds: 350),
          decoration: BoxDecoration(
            color: StudioColors.controlHover,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: StudioColors.borderStrong),
          ),
          textStyle: const TextStyle(fontSize: 11, color: StudioColors.textPrimary),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: StudioColors.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: StudioColors.borderStrong),
          ),
        ),
      ),
      home: const EditorShell(),
    );
  }
}
