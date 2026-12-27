import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/editor_controller.dart';
import 'studio_tokens.dart';

/// 280px right context-sensitive Inspector panel (Caption | Video | Audio).
class InspectorPanel extends ConsumerWidget {
  const InspectorPanel({super.key, this.width = 280});

  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final ctrl = ref.read(editorControllerProvider.notifier);

    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: StudioColors.panel,
        border: Border(left: BorderSide(color: StudioColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Underline tabs matching CapCut / Resolve Inspector
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: StudioColors.border)),
            ),
            child: Row(
              children: [
                _InspectorTabItem(
                  label: 'Caption',
                  active: state.inspectorTab == InspectorTab.caption,
                  onTap: () => ctrl.setInspectorTab(InspectorTab.caption),
                ),
                const SizedBox(width: 14),
                _InspectorTabItem(
                  label: 'Video',
                  active: state.inspectorTab == InspectorTab.video,
                  onTap: () => ctrl.setInspectorTab(InspectorTab.video),
                ),
                const SizedBox(width: 14),
                _InspectorTabItem(
                  label: 'Audio',
                  active: state.inspectorTab == InspectorTab.audio,
                  onTap: () => ctrl.setInspectorTab(InspectorTab.audio),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildTabBody(state, ctrl),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(EditorState state, EditorController ctrl) {
    switch (state.inspectorTab) {
      case InspectorTab.video:
        return _VideoInspector(state: state, ctrl: ctrl);
      case InspectorTab.audio:
        return _AudioInspector(state: state, ctrl: ctrl);
      case InspectorTab.caption:
        return _CaptionInspector(state: state, ctrl: ctrl);
    }
  }
}

class _InspectorTabItem extends StatelessWidget {
  const _InspectorTabItem({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? StudioColors.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? StudioColors.textPrimary : StudioColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _CaptionInspector extends StatelessWidget {
  const _CaptionInspector({required this.state, required this.ctrl});

  final EditorState state;
  final EditorController ctrl;

  @override
  Widget build(BuildContext context) {
    final tpl = state.activeTemplate;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StudioSectionLabel(
          'Typography',
          trailing: InkWell(
            onTap: ctrl.toggleUppercaseOverride,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: StudioColors.control,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: StudioColors.border),
              ),
              child: Text(
                state.effectiveUppercase ? 'UPPER' : 'Title',
                style: studioMonoStyle(
                  fontSize: 9,
                  color: StudioColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Font family dropdown (Latvian + Cyrillic safe SIL OFL stack)
        Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: StudioColors.control,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: StudioColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: state.fontFamily,
              isExpanded: true,
              isDense: true,
              dropdownColor: StudioColors.controlHover,
              style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
              items: kSupportedFonts
                  .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                  .toList(),
              onChanged: (v) {
                if (v != null) ctrl.setFontFamily(v);
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        StudioSectionLabel(
          'Size',
          trailing: Text(
            '${state.fontSizePx.round()} px',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.fontSizePx,
          min: 36,
          max: 96,
          onChanged: ctrl.setFontSizePx,
        ),
        const SizedBox(height: 4),
        StudioSectionLabel(
          'Position Y',
          trailing: Text(
            '${(state.positionY * 100).round()}%',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.positionY,
          min: 0.15,
          max: 0.88,
          onChanged: ctrl.setPositionY,
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 12),
        const StudioSectionLabel('Active Word Color'),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: kCaptionColorSwatches.map((hex) {
            final selected = state.activeColorHex == hex;
            return GestureDetector(
              onTap: () => ctrl.setActiveColorHex(hex),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Color(hex),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: selected
                        ? StudioColors.accent
                        : StudioColors.borderStrong,
                    width: selected ? 2 : 1,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _TogglePropertyRow(
          label: 'Behind speaker layer',
          value: tpl.behindSubject,
          onChanged: (_) => ctrl.setTemplate(
            tpl.behindSubject ? 'hormozi-pop' : 'behind-subject',
          ),
        ),
        const SizedBox(height: 12),
        const StudioSectionLabel('Bilingual Sub-Line'),
        const SizedBox(height: 6),
        Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: StudioColors.control,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: StudioColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: state.bilingualTarget,
              isExpanded: true,
              isDense: true,
              dropdownColor: StudioColors.controlHover,
              style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 'off', child: Text('Off')),
                DropdownMenuItem(value: 'en', child: Text('English (EN)')),
                DropdownMenuItem(value: 'ru', child: Text('Russian (RU)')),
                DropdownMenuItem(value: 'lv', child: Text('Latvian (LV)')),
              ],
              onChanged: (v) {
                if (v != null) ctrl.setBilingualTarget(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _VideoInspector extends StatelessWidget {
  const _VideoInspector({required this.state, required this.ctrl});

  final EditorState state;
  final EditorController ctrl;

  @override
  Widget build(BuildContext context) {
    final m = state.magic;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StudioSectionLabel(
          'Scale',
          trailing: Text(
            '${(state.videoScale * 100).round()}%',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.videoScale,
          min: 0.8,
          max: 1.5,
          onChanged: ctrl.setVideoScale,
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _TogglePropertyRow(
          label: 'Auto-zoom on emphasis',
          value: m.autoZoom,
          onChanged: (v) => ctrl.updateMagic(m.copyWith(autoZoom: v)),
        ),
        const SizedBox(height: 10),
        _TogglePropertyRow(
          label: 'Speaker cutout matte',
          value: m.subjectCutout,
          onChanged: (v) => ctrl.updateMagic(m.copyWith(subjectCutout: v)),
        ),
        const SizedBox(height: 12),
        const StudioSectionLabel('Eye Contact'),
        const SizedBox(height: 6),
        Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: StudioColors.control,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: StudioColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<EyeContactMode>(
              value: m.eyeContact,
              isExpanded: true,
              isDense: true,
              dropdownColor: StudioColors.controlHover,
              style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
              items: const [
                DropdownMenuItem(value: EyeContactMode.off, child: Text('Off')),
                DropdownMenuItem(
                  value: EyeContactMode.shaderWarp,
                  child: Text('Shader Warp (60fps)'),
                ),
                DropdownMenuItem(
                  value: EyeContactMode.neuralDesktop,
                  child: Text('Neural Gaze (Desktop)'),
                ),
              ],
              onChanged: (v) {
                if (v != null) ctrl.updateMagic(m.copyWith(eyeContact: v));
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AudioInspector extends StatelessWidget {
  const _AudioInspector({required this.state, required this.ctrl});

  final EditorState state;
  final EditorController ctrl;

  @override
  Widget build(BuildContext context) {
    final m = state.magic;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StudioSectionLabel(
          'Volume',
          trailing: Text(
            '${state.audioVolumeDb >= 0 ? '+' : ''}${state.audioVolumeDb.toStringAsFixed(1)} dB',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.audioVolumeDb,
          min: -24,
          max: 6,
          onChanged: ctrl.setAudioVolumeDb,
        ),
        const SizedBox(height: 6),
        StudioSectionLabel(
          'Cut Crossfade',
          trailing: Text(
            '${state.crossfadeMs} ms',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.crossfadeMs.toDouble(),
          min: 0,
          max: 120,
          onChanged: (v) => ctrl.setCrossfadeMs(v.round()),
        ),
        const SizedBox(height: 6),
        StudioSectionLabel(
          'Silence Threshold',
          trailing: Text(
            '${state.silenceMinPauseMs} ms',
            style: studioMonoStyle(fontSize: 10, color: StudioColors.textPrimary),
          ),
        ),
        StudioSlider(
          value: state.silenceMinPauseMs.toDouble(),
          min: 200,
          max: 1200,
          onChanged: (v) => ctrl.setSilenceMinPauseMs(v.round()),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _TogglePropertyRow(
          label: 'DeepFilterNet denoise',
          value: m.denoise,
          onChanged: (v) => ctrl.updateMagic(m.copyWith(denoise: v)),
        ),
        const SizedBox(height: 10),
        _TogglePropertyRow(
          label: 'Silence trim (Silero VAD)',
          value: m.silenceTrim,
          onChanged: (v) => ctrl.updateMagic(m.copyWith(silenceTrim: v)),
        ),
      ],
    );
  }
}

class _TogglePropertyRow extends StatelessWidget {
  const _TogglePropertyRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: StudioColors.textPrimary),
          ),
        ),
        StudioToggle(value: value, onChanged: onChanged),
      ],
    );
  }
}
