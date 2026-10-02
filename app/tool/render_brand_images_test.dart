// Renders BrandMark into the iOS launch image and the home-screen app icon so
// they match the in-app logo. Re-run after changing BrandMark:
//   ./scripts/flutterw test tool/render_brand_images_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:damgobom/ui/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const launchSize = 96.0; // Keep in sync with LaunchScreen.storyboard and app.dart.
const launchDir = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
const iconDir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

void main() {
  testWidgets('render launch image and app icon', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final font = File(
        '../.tools/flutter/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
      ).readAsBytes();
      await (FontLoader('MaterialIcons')
            ..addFont(font.then(ByteData.sublistView)))
          .load();
    });

    // Launch image: the rounded tile on a transparent background.
    var boundary = await render(tester, const BrandMark(size: launchSize));
    for (final scale in [1, 2, 3]) {
      final name = scale == 1 ? 'LaunchImage' : 'LaunchImage@${scale}x';
      final png = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: scale.toDouble());
        return image.toByteData(format: ui.ImageByteFormat.png);
      });
      File('$launchDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }

    // App icon: square and opaque; iOS applies its own rounded mask and the
    // App Store rejects icons with an alpha channel. Same glyph proportion.
    final names = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png');
    for (final file in Directory(iconDir).listSync().whereType<File>()) {
      final match = names.firstMatch(file.path);
      if (match == null) continue;
      final pixels =
          (double.parse(match[1]!) * int.parse(match[2]!)).round();
      final size = pixels.toDouble();
      boundary = await render(
        tester,
        SizedBox.square(
          dimension: size,
          child: ColoredBox(
            color: green,
            child: Center(
              child: Icon(
                Icons.bookmark_rounded,
                color: cream,
                size: size * 24 / 34,
              ),
            ),
          ),
        ),
      );
      final rgba = await tester.runAsync(() async {
        final image = await boundary.toImage();
        return image.toByteData();
      });
      file.writeAsBytesSync(opaquePng(pixels, rgba!.buffer.asUint8List()));
    }
  });
}

Future<RenderRepaintBoundary> render(WidgetTester tester, Widget child) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: RepaintBoundary(key: key, child: child)),
    ),
  );
  return key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
}

// Minimal RGB PNG encoder (drops alpha).
Uint8List opaquePng(int size, Uint8List rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < size; y++) {
    raw.addByte(0);
    for (var x = 0; x < size; x++) {
      final i = (y * size + x) * 4;
      raw.add(rgba.sublist(i, i + 3));
    }
  }
  Uint8List chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    return (BytesBuilder()
          ..add(_u32(data.length))
          ..add(body)
          ..add(_u32(_crc(body))))
        .toBytes();
  }

  return (BytesBuilder()
        ..add([137, 80, 78, 71, 13, 10, 26, 10])
        ..add(chunk('IHDR', [..._u32(size), ..._u32(size), 8, 2, 0, 0, 0]))
        ..add(chunk('IDAT', ZLibCodec().encode(raw.toBytes())))
        ..add(chunk('IEND', [])))
      .toBytes();
}

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

int _crc(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}
