// Rebuild launcher assets from the same vector scene used in the app.
// Run with flutter test tool/launcher.dart.
import 'dart:io';
import 'dart:ui';
import 'package:bengo/art.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Paint BenGo launcher artwork', () async {
    Future<void> render(String path, int pixels) async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(pixels / 166);
      canvas.translate(-132, -18);
      Landscape(
        const AlwaysStoppedAnimation(0),
        false,
      ).paint(canvas, const Size(300, 200));
      final image = await recorder.endRecording().toImage(pixels, pixels);
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    }

    for (final e in {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      await render(
        'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
        e.value,
      );
    }
    for (final file in Directory(
      'ios/Runner/Assets.xcassets/AppIcon.appiconset',
    ).listSync()) {
      final m = RegExp(
        r'Icon-App-([0-9.]+)x.*@([123])x.png',
      ).firstMatch(file.path);
      if (m != null) {
        await render(
          file.path,
          (double.parse(m[1]!) * int.parse(m[2]!)).round(),
        );
      }
    }
    for (final n in [192, 512]) {
      await render('web/icons/Icon-$n.png', n);
      await render('web/icons/Icon-maskable-$n.png', n);
    }
    await render('web/favicon.png', 48);
  });
}
