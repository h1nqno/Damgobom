import 'package:flutter/material.dart';

import '../library.dart';

const ink = Color(0xFF243C32);
const green = Color(0xFF35634C);
const muted = Color(0xFF647168);
const paper = Color(0xFFF7F8F2);
const line = Color(0xFFE3E8DF);
const cream = Color(0xFFF2F5DF); // Logo bookmark and launch background.

ThemeData appTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: green,
        brightness: Brightness.light,
      ).copyWith(
        primary: green,
        surface: paper,
        onSurface: ink,
        outlineVariant: line,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'NotoSansKR',
  );
  // No touch highlight or ripple anywhere in the app (product decision).
  const noPress = WidgetStatePropertyAll<Color>(Colors.transparent);
  return base.copyWith(
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    navigationBarTheme: const NavigationBarThemeData(overlayColor: noPress),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(overlayColor: noPress),
    ),
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerTheme: const DividerThemeData(color: line),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

// Press feedback for the whole app: a slight shrink instead of a highlight.
// Uses a raw Listener so it never competes with the child's own gestures.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = .97});
  final Widget child;
  final double scale;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  void press(bool value) {
    if (down != value) setState(() => down = value);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => press(true),
    onPointerUp: (_) => press(false),
    onPointerCancel: (_) => press(false),
    child: AnimatedScale(
      scale: down ? widget.scale : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

// App-styled dialog. Returns true only when confirmed. A null [cancelLabel]
// shows a single button (notice); [destructive] colors the confirm button red.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel = '취소',
  bool destructive = false,
}) async {
  const label = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final ok = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .32),
    builder: (context) => Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.4,
                  color: ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  letterSpacing: -.2,
                  color: muted,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  if (cancelLabel != null) ...[
                    Expanded(
                      child: Pressable(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: EdgeInsets.zero,
                            backgroundColor: const Color(0xFFF0F3EB),
                            foregroundColor: ink,
                            textStyle: label,
                            shape: shape,
                          ),
                          child: Text(cancelLabel),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Pressable(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: EdgeInsets.zero,
                          backgroundColor: destructive
                              ? const Color(0xFFC4473B)
                              : null,
                          textStyle: label,
                          shape: shape,
                        ),
                        child: Text(confirmLabel),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color = green,
    this.background = const Color(0xFFE8EFE3),
  });
  final String text;
  final Color color, background;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ),
  );
}

// Logo tile. The iOS launch image and app icon are rendered from it
// (tool/render_brand_images_test.dart) so they stay identical.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: green,
      borderRadius: BorderRadius.circular(size * 11 / 34),
    ),
    child: Icon(Icons.bookmark_rounded, color: cream, size: size * 24 / 34),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BrandMark(),
      SizedBox(width: 9),
      Text(
        '담고봄',
        style: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
        ),
      ),
    ],
  );
}

// Original vector artwork; no network thumbnails or content fetching.
class LinkArt extends StatelessWidget {
  const LinkArt({super.key, this.link, this.height = 140});
  final SavedLink? link;
  final double height;
  @override
  Widget build(BuildContext context) {
    final kind = link?.sampleKey ?? (link?.isVideo == true ? 'video' : 'link');
    final colors = switch (kind) {
      'morning' => [const Color(0xFFEAEED9), const Color(0xFF879D68)],
      'space' => [const Color(0xFFECE2D2), const Color(0xFFA8845D)],
      'focus' => [const Color(0xFFDDE8EB), const Color(0xFF769BA4)],
      _ => [const Color(0xFFE4EBE3), const Color(0xFF80967C)],
    };
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _Artwork(colors, kind)),
        ),
      ),
    );
  }
}

class _Artwork extends CustomPainter {
  _Artwork(this.colors, this.kind);
  final List<Color> colors;
  final String kind;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colors[0];
    canvas.drawRect(Offset.zero & size, paint);
    final center = Offset(size.width * .5, size.height * .52);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final scale = size.height / 140;
    canvas.scale(scale);
    paint.color = Colors.white.withValues(alpha: .38);
    canvas.drawCircle(const Offset(48, -28), 51, paint);
    paint.color = colors[1].withValues(alpha: .12);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 39), width: 145, height: 20),
      paint,
    );
    if (kind == 'morning' || kind == 'video') {
      paint.color = const Color(0xFFF5CB72);
      canvas.drawCircle(const Offset(40, -32), 24, paint);
      paint.color = colors[1];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-52, -28, 59, 69),
          const Radius.circular(14),
        ),
        paint,
      );
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7;
      canvas.drawOval(const Rect.fromLTWH(-4, -14, 30, 33), paint);
      paint
        ..style = PaintingStyle.fill
        ..color = Colors.white.withValues(alpha: .72);
      canvas.drawOval(const Rect.fromLTWH(-46, -25, 47, 12), paint);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-28, -39), const Offset(-23, -52), paint);
      paint.style = PaintingStyle.fill;
    } else if (kind == 'space') {
      paint.color = colors[1];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-62, 2, 112, 34),
          const Radius.circular(9),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-56, -31, 100, 49),
          const Radius.circular(12),
        ),
        paint,
      );
      paint.color = const Color(0xFFE1CBAD);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-43, -20, 34, 27),
          const Radius.circular(5),
        ),
        paint,
      );
      paint.color = green;
      canvas.drawOval(const Rect.fromLTWH(55, -44, 18, 40), paint);
      canvas.drawOval(const Rect.fromLTWH(38, -27, 29, 16), paint);
      paint.color = const Color(0xFFFDFBF5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(48, -4, 30, 41),
          const Radius.circular(5),
        ),
        paint,
      );
    } else {
      canvas.rotate(-.13);
      paint.color = colors[1];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-44, -45, 88, 91),
          const Radius.circular(7),
        ),
        paint,
      );
      paint.color = const Color(0xFFFAF9F0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-38, -48, 79, 88),
          const Radius.circular(6),
        ),
        paint,
      );
      paint
        ..color = colors[1]
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var y = -20.0; y < 25; y += 14) {
        canvas.drawLine(Offset(-22, y), Offset(22, y), paint);
      }
      paint.color = const Color(0xFFF1C774);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(31, -30, 10, 69),
          const Radius.circular(3),
        ),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Artwork oldDelegate) =>
      kind != oldDelegate.kind;
}
