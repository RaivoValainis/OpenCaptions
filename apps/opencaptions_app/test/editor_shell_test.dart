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
    await tester.pumpAndSettle();
  }

  testWidgets('renders cleanly on iPhone (390x844) with ripple cut & undo', (tester) async {
    await pumpAtSize(tester, const Size(390, 844));
    expect(find.text('OpenCaptions'), findsOneWidget);
    expect(find.text('Transcript'), findsOneWidget);

    // Tap "Sveiki," word chip to ripple cut
    await tester.tap(find.byKey(const ValueKey('word-w1')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Undo'), findsOneWidget);

    // Switch bottom nav tab to Style
    await tester.tap(find.text('Style'));
    await tester.pumpAndSettle();
    expect(find.text('Hormozi Pop'), findsOneWidget);
    expect(find.text('Behind Subject'), findsOneWidget);
  });

  testWidgets('renders cleanly on iPadOS (1024x1366)', (tester) async {
    await pumpAtSize(tester, const Size(1024, 1366));
    expect(find.text('Transcript'), findsOneWidget);
    expect(find.text('Caption Styles'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
  });

  testWidgets('renders cleanly on Desktop (1440x900) and toggles teleprompter', (tester) async {
    await pumpAtSize(tester, const Size(1440, 900));
    expect(find.text('Caption Styles'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('On-Device Models (Ungated HF)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('On-Device Models (Ungated HF)'), findsOneWidget);

    await tester.tap(find.byTooltip('Teleprompter'));
    await tester.pumpAndSettle();
    expect(find.text('Teleprompter'), findsOneWidget);
  });
}
