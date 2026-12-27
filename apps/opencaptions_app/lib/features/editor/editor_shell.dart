import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'inspector_panel.dart';
import 'left_workspace.dart';
import 'monitor_pane.dart';
import 'studio_tokens.dart';
import 'studio_topbar.dart';
import 'timeline_panel.dart';

/// Adaptive Pro NLE shell across Desktop (>=1100), Tablet (700..1100), and Phone (<700).
class EditorShell extends ConsumerStatefulWidget {
  const EditorShell({super.key});

  @override
  ConsumerState<EditorShell> createState() => _EditorShellState();
}

class _EditorShellState extends ConsumerState<EditorShell> {
  int _mobileTab = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;

        // Desktop 3-pane NLE studio + full magnetic timeline
        if (w >= 1100) {
          return const Scaffold(
            backgroundColor: StudioColors.well,
            body: Column(
              children: [
                StudioTopBar(compact: false),
                Expanded(
                  child: Row(
                    children: [
                      LeftWorkspace(railWidth: 54, paneWidth: 300),
                      Expanded(child: MonitorPane()),
                      InspectorPanel(width: 280),
                    ],
                  ),
                ),
                TimelinePanel(height: 220),
              ],
            ),
          );
        }

        // Tablet / iPadOS 2-column studio + full timeline
        if (w >= 700) {
          return const Scaffold(
            backgroundColor: StudioColors.well,
            body: Column(
              children: [
                StudioTopBar(compact: false),
                Expanded(
                  child: Row(
                    children: [
                      LeftWorkspace(railWidth: 48, paneWidth: 268),
                      Expanded(child: MonitorPane()),
                    ],
                  ),
                ),
                TimelinePanel(height: 204),
              ],
            ),
          );
        }

        // Phone layout (iPhone / Android): vertical stage + tabbed sheet + bottom rail
        final mobilePanels = const [
          TranscriptWorkspacePane(),
          TimelinePanel(height: 210),
          CaptionsWorkspacePane(),
          MagicWorkspacePane(),
          ModelsWorkspacePane(),
        ];

        return Scaffold(
          backgroundColor: StudioColors.well,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const StudioTopBar(compact: true),
                const Expanded(flex: 5, child: MonitorPane()),
                const Divider(height: 1),
                Expanded(
                  flex: 5,
                  child: Container(
                    color: StudioColors.panel,
                    child: mobilePanels[_mobileTab],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _MobileBottomNav(
            selectedIndex: _mobileTab,
            onSelect: (i) => setState(() => _mobileTab = i),
          ),
        );
      },
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.subtitles_outlined, 'Script'),
      (Icons.view_timeline_outlined, 'Cut'),
      (Icons.style_outlined, 'Style'),
      (Icons.auto_fix_high_outlined, 'Magic'),
      (Icons.memory_outlined, 'Models'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: StudioColors.rail,
        border: Border(top: BorderSide(color: StudioColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 54,
          child: Row(
            children: List.generate(items.length, (i) {
              final active = selectedIndex == i;
              final item = items[i];
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        item.$1,
                        size: 19,
                        color: active
                            ? StudioColors.accent
                            : StudioColors.textMuted,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.$2,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? StudioColors.textPrimary
                              : StudioColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
