import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:opencaptions_app/core/rust_bridge.dart';

void main() {
  test('live dart:ffi calls compiled Rust ocap_ffi library', () {
    final candidates = [
      '../../target/debug/ocap_ffi.dll',
      '../../target/release/ocap_ffi.dll',
      '../../target/debug/libocap_ffi.dylib',
      '../../target/debug/libocap_ffi.so',
    ];
    final found = candidates.firstWhere(
      (p) => File(p).existsSync(),
      orElse: () => '',
    );
    if (found.isEmpty) {
      markTestSkipped('ocap_ffi native library not built in target/');
      return;
    }

    final bridge = NativeOcapBridge.tryLoad(libraryPath: found);
    expect(bridge, isNotNull);
    expect(bridge!.isNative, isTrue);

    final projectJson = bridge.createProjectJson(
      name: 'Rīga Test',
      languageCode: 'lv',
    );
    expect(projectJson, contains('whisper-large-v3-lv-late-cv19'));
    expect(projectJson, contains('Rīga Test'));

    final modelsJson = bridge.listModelsJson();
    expect(modelsJson, contains('gigaam-v3-e2e-rnnt'));
    expect(modelsJson, contains('parakeet-tdt-0.6b-v2'));
    expect(modelsJson, contains('translategemma-4b-q4km'));

    final fillersJson = bridge.detectFillersJson(projectJson);
    expect(fillersJson, contains('"flagged_count":0'));
  });
}
