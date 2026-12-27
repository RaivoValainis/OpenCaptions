import 'package:material_ui/material_ui.dart';
import '../../core/rust_bridge.dart';

class EditorShell extends StatefulWidget {
  const EditorShell({super.key});

  @override
  State<EditorShell> createState() => _EditorShellState();
}

class _EditorShellState extends State<EditorShell> {
  int _mobileTab = 0;
  String _selectedTemplate = 'hormozi-pop';
  String _selectedLanguage = 'lv';
  final Set<String> _deletedWordIds = {};

  final List<({String id, String text, String time})> _demoWords = const [
    (id: 'w1', text: 'Sveiki,', time: '00:00.0'),
    (id: 'w2', text: 'šodien', time: '00:00.4'),
    (id: 'w3', text: 'ēē', time: '00:00.9'),
    (id: 'w4', text: 'parādīšu', time: '00:01.2'),
    (id: 'w5', text: 'OpenCaptions', time: '00:01.8'),
    (id: 'w6', text: '— ātri', time: '00:02.5'),
    (id: 'w7', text: 'un', time: '00:02.9'),
    (id: 'w8', text: 'bezmaksas!', time: '00:03.1'),
  ];

  static const _templates = [
    ('hormozi-pop', 'Hormozi Pop'),
    ('karaoke-pill', 'Karaoke Pill'),
    ('minimal-editorial', 'Minimal Editorial'),
    ('behind-subject', 'Behind Subject'),
    ('bilingual-dual', 'Bilingual Dual'),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        if (isWide) {
          return Scaffold(
            appBar: _buildAppBar(),
            body: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(width: 280, child: _buildLeftPanel()),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 2, child: _buildPreviewPane()),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 2, child: _buildTranscriptPane()),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SizedBox(height: 132, child: _buildTimelineBar()),
              ],
            ),
          );
        }

        final pages = [
          _buildTranscriptPane(),
          _buildTimelineBar(),
          _buildTemplatesPane(),
          _buildMagicPane(),
          _buildModelsPane(),
        ];

        return Scaffold(
          appBar: _buildAppBar(),
          body: Column(
            children: [
              Expanded(flex: 5, child: _buildPreviewPane()),
              const Divider(height: 1),
              Expanded(flex: 6, child: pages[_mobileTab]),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _mobileTab,
            onDestinationSelected: (i) => setState(() => _mobileTab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.subtitles_outlined), label: 'Transcript'),
              NavigationDestination(icon: Icon(Icons.view_timeline_outlined), label: 'Timeline'),
              NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Styles'),
              NavigationDestination(icon: Icon(Icons.auto_fix_high_outlined), label: 'Magic'),
              NavigationDestination(icon: Icon(Icons.download_for_offline_outlined), label: 'Models'),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text('OpenCaptions', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _selectedLanguage,
            items: const [
              DropdownMenuItem(value: 'lv', child: Text('LV · AiLab')),
              DropdownMenuItem(value: 'en', child: Text('EN · Parakeet')),
              DropdownMenuItem(value: 'ru', child: Text('RU · GigaAM')),
              DropdownMenuItem(value: 'auto', child: Text('AUTO · Turbo')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _selectedLanguage = v);
            },
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Teleprompter',
          onPressed: () {},
          icon: const Icon(Icons.videocam_outlined),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildLeftPanel() {
    return ListView(
      children: [
        _buildTemplatesPane(),
        const Divider(height: 1),
        _buildMagicPane(),
        const Divider(height: 1),
        _buildModelsPane(),
      ],
    );
  }

  Widget _buildPreviewPane() {
    final visibleText = _demoWords
        .where((w) => !_deletedWordIds.contains(w.id))
        .take(3)
        .map((w) => w.text)
        .join(' ');
    return Container(
      color: const Color(0xFF05070D),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white12),
          ),
          alignment: const Alignment(0, 0.45),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            visibleText.isEmpty ? '...' : visibleText.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFFE600),
              shadows: [Shadow(blurRadius: 8, color: Colors.black)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTranscriptPane() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Transcript-First Edit (tap word to ripple cut)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _demoWords.map((w) {
              final deleted = _deletedWordIds.contains(w.id);
              return FilterChip(
                label: Text(
                  w.text,
                  style: TextStyle(
                    decoration: deleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                selected: !deleted,
                onSelected: (_) {
                  setState(() {
                    if (deleted) {
                      _deletedWordIds.remove(w.id);
                    } else {
                      _deletedWordIds.add(w.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatesPane() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Viral Templates', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _templates.map((t) {
              return ChoiceChip(
                label: Text(t.$2),
                selected: _selectedTemplate == t.$1,
                onSelected: (_) => setState(() => _selectedTemplate = t.$1),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMagicPane() {
    return const Padding(
      padding: EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Captions Magic (On-Device)', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 6),
          Text('• Silero VAD v6 silence & filler trim'),
          Text('• DeepFilterNet v3 voice isolation'),
          Text('• MediaPipe auto-zoom & eye framing'),
          Text('• Apple Vision / MODNet speaker cutout'),
          Text('• AI Eye Contact (shader warp + desktop)'),
        ],
      ),
    );
  }

  Widget _buildModelsPane() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('On-Device Model Packs (HF)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ...kDefaultModelPacks.map(
            (m) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('${m.languages} · ${m.title} (${m.sizeLabel})'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFF0B1120),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Multi-Track Timeline', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          LinearProgressIndicator(value: 0.42),
          SizedBox(height: 6),
          Text(
            'Tracks: Main Video · B-Roll · Voice (DeepFilterNet) · Captions (ocaptpl)',
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
