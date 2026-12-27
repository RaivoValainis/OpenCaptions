import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opencaptions_app/main.dart';

void main() {
  Future<void> pumpAtSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: OpenCaptionsApp()));
    await tester.pump();
  }

  testWidgets('renders cleanly on iPhone (390x844) with ripple cut & style switch',
      (tester) async {
    await pumpAtSize(tester, const Size(390, 844));
    expect(find.text('OpenCaptions'), findsOneWidget);
    expect(find.text('Transcript'), findsOneWidget);

    // Click word span to ripple cut + seek
    await tester.tap(find.byKey(const ValueKey('word-w1')));
    await tester.pump();
    expect(find.byTooltip('Undo'), findsOneWidget);

    // Switch bottom nav tab to Style
    await tester.tap(find.text('Style'));
    await tester.pump();
    expect(find.text('Hormozi Pop'), findsOneWidget);
    expect(find.text('Behind Subject'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tpl-behind-subject')));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Placed behind cutout speaker'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Placed behind cutout speaker'), findsOneWidget);
  });

  testWidgets('renders cleanly on iPadOS (1024x1366)', (tester) async {
    await pumpAtSize(tester, const Size(1024, 1366));
    expect(find.text('Transcript'), findsOneWidget);
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('V1'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
  });

  testWidgets('renders cleanly on Desktop (1440x900) with playback, inspector & teleprompter',
      (tester) async {
    await pumpAtSize(tester, const Size(1440, 900));
    expect(find.text('OpenCaptions'), findsOneWidget);
    expect(find.text('Rīga Launch Reel'), findsOneWidget);
    expect(find.text('Transcript'), findsOneWidget);
    expect(find.text('Caption'), findsOneWidget);
    expect(find.text('Video'), findsWidgets);
    expect(find.text('Audio'), findsOneWidget);

    // Toggle Play / Pause in transport bar
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();

    // Switch Inspector tabs
    await tester.tap(find.text('Video').first);
    await tester.pump();
    expect(find.text('Auto-zoom on emphasis'), findsOneWidget);

    await tester.tap(find.text('Audio'));
    await tester.pump();
    expect(find.text('Cut Crossfade'), findsOneWidget);

    // Switch left rail to Models
    await tester.tap(find.text('Models'));
    await tester.pump();
    expect(find.text('AI Models'), findsOneWidget);

    // Toggle Teleprompter overlay
    await tester.tap(find.byTooltip('Teleprompter'));
    await tester.pump();
    expect(find.text('Teleprompter'), findsOneWidget);
  });
}
