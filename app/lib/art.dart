import 'dart:math' as math;
import 'package:flutter/material.dart';

const ink = Color(0xff261b4e),
    jade = Color(0xff5c38db),
    paper = Color(0xfff8f7ff),
    red = Color(0xffd63464),
    muted = Color(0xff655f80),
    butter = Color(0xffffe298),
    mint = Color(0xffe9e4ff);

class Scene extends StatefulWidget {
  const Scene({super.key, this.game = false, this.height = 196});
  final double height;
  final bool game;
  @override
  State<Scene> createState() => _SceneState();
}

class _SceneState extends State<Scene> with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();
  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: CustomPaint(painter: Landscape(motion, widget.game)),
      ),
    ),
  );
}

class Landscape extends CustomPainter {
  Landscape(this.motion, this.game) : super(repaint: motion);
  final Animation<double> motion;
  final bool game;
  @override
  bool shouldRepaint(Landscape old) => old.game != game;
  @override
  void paint(Canvas c, Size size) {
    final t = motion.value * math.pi * 2;
    final scale = size.height / 200;
    c.scale(scale);
    final w = size.width / scale;
    void oval(double x, double y, double rx, double ry, int col) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        Paint()..color = Color(col),
      );
    }

    void shape(Path path, int col, [double? stroke]) {
      final p = Paint()
        ..color = Color(col)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (stroke != null) {
        p.style = PaintingStyle.stroke;
        p.strokeWidth = stroke;
      }
      c.drawPath(path, p);
    }

    void box(double x, double y, double a, double b, int col, [double r = 0]) =>
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, a, b),
            Radius.circular(r),
          ),
          Paint()..color = Color(col),
        );
    const white = 0xfffff6db,
        black = 0xff382b2a,
        orange = 0xfff89039,
        shadow = 0xffc55229;
    final sky = Rect.fromLTWH(0, 0, w, 200);
    c.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: game
              ? [const Color(0xff24185f), const Color(0xffb080ff)]
              : [const Color(0xffb6b9ff), const Color(0xfff9d9ff)],
        ).createShader(sky),
    );
    oval(w * .58, 69, 45, 45, game ? white : 0xffff815a);
    for (int i = 0; i < 6; i++) {
      final x = w * (i * .19) + math.sin(t + i) * 11, y = 28.0 + i % 3 * 21;
      box(x - 30, y, 60, 6, 0x99fff8dd, 4);
      box(x - 12, y - 6, 31, 7, 0x99fff8dd, 5);
    }
    final m = w * .43;
    shape(
      Path()
        ..moveTo(m - 145, 158)
        ..quadraticBezierTo(m - 70, 125, m - 15, 58)
        ..lineTo(m + 14, 58)
        ..quadraticBezierTo(m + 67, 123, m + 145, 158)
        ..close(),
      0xff8c77dc,
    );
    shape(
      Path()
        ..moveTo(m - 55, 102)
        ..lineTo(m - 15, 58)
        ..lineTo(m + 14, 58)
        ..lineTo(m + 57, 105)
        ..lineTo(m + 16, 85)
        ..lineTo(m + 24, 99)
        ..lineTo(m - 4, 82)
        ..lineTo(m - 27, 101)
        ..lineTo(m - 22, 87)
        ..close(),
      white,
    );
    for (int i = 0; i < 2; i++) {
      for (int j = 0; j < w / 32 + 2; j++) {
        oval(
          j * 32,
          175 + i * 18 + math.sin(j * 0.8 + i * 2) * 13,
          42,
          53,
          i == 0 ? 0xff7557c6 : 0xff463196,
        );
      }
    }
    for (final x in [39.0, 97.0]) {
      box(x, 95, 9, 92, 0xffc7442a);
      box(x, 160, 9, 26, ink.toARGB32());
    }
    box(27, 115, 91, 7, 0xffd54c2c);
    box(22, 99, 100, 8, 0xffef5b35);
    shape(
      Path()
        ..moveTo(16, 90)
        ..quadraticBezierTo(70, 101, 127, 90)
        ..lineTo(120, 99)
        ..quadraticBezierTo(70, 107, 23, 99)
        ..close(),
      0xff213e3d,
    );
    box(66, 102, 13, 16, 0xff843d29);
    box(69, 105, 7, 10, 0xffffcf5d);
    for (int i = 0; i < 26; i++) {
      final x = (i * 71.7 + motion.value * w) % w;
      final y = (i * 47.0 + motion.value * 200) % 200;
      c.save();
      c.translate(x, y);
      c.rotate(t + i);
      oval(0, 0, 4, 2, 0xffffcec2);
      c.restore();
    }
    box(0, 181, w, 30, 0xffb76039);
    box(0, 177, w, 9, 0xffe7aa62, 3);
    for (double i = 33; i < w; i += 65) {
      box(i, 177, 2, 9, 0xffbb784d);
    }
    c.save();
    c.translate(w * .72, 112 + math.sin(t * 2) * 3);
    if (w < 320) c.scale(.86);
    c.rotate(math.sin(t) * .045);
    // Yuki's ears, cheeks, scarf and paws
    oval(0, 51, 47, 42, shadow);
    oval(0, 51, 45, 41, orange);
    oval(0, 62, 29, 26, white);
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(sign, 1);
      shape(
        Path()
          ..moveTo(13, -31)
          ..quadraticBezierTo(44, -76, 53, -66)
          ..quadraticBezierTo(64, -47, 54, 1)
          ..close(),
        shadow,
      );
      shape(
        Path()
          ..moveTo(14, -31)
          ..quadraticBezierTo(44, -73, 51, -65)
          ..quadraticBezierTo(62, -47, 54, 0)
          ..close(),
        orange,
      );
      shape(
        Path()
          ..moveTo(28, -32)
          ..lineTo(49, -55)
          ..lineTo(51, -18)
          ..close(),
        0xff713d35,
      );
      c.restore();
    }
    oval(0, 43, 48, 14, 0xffad3825);
    oval(0, 40, 50, 13, 0xfff05636);
    oval(1, 52, 8, 8, 0xffffc34a);
    oval(0, 4, 62, 43, shadow);
    oval(0, 0, 62, 45, orange);
    shape(
      Path()
        ..moveTo(-63, 1)
        ..quadraticBezierTo(-36, 0, 0, 20)
        ..quadraticBezierTo(36, 0, 63, 1)
        ..quadraticBezierTo(54, 43, 0, 45)
        ..quadraticBezierTo(-54, 43, -63, 1),
      white,
    );
    for (final sign in [-1.0, 1.0]) {
      final x = sign * 25;
      oval(x, 2, 4.6, math.sin(t * 3) > .985 ? 1 : 7, black);
      oval(x * 1.45, 14, 8, 4, 0xffffb097);
      oval(x, -13, 5, 2.5, white);
      shape(
        Path()
          ..moveTo(0, 18)
          ..quadraticBezierTo(sign * 5, 26, sign * 10, 19),
        black,
        2,
      );
    }
    oval(0, 15, 6, 4, black);
    box(-49, -33, 98, 13, white, 6);
    oval(0, -27, 5, 5, 0xffe65335);
    c.restore();
    for (final x in [-31.0, 31.0]) {
      oval(w * .72 + x, 179, 15, 10, shadow);
      oval(w * .72 + x, 176, 15, 10, white);
    }
    if (game) {
      for (double i = 0; i < w + 100; i += 100) {
        final x = (i + motion.value * 100) % (w + 100) - 50;
        oval(x, 181, 36, 9, 0xff863d34);
        oval(x, 178, 36, 9, 0xffb2eadc);
        oval(x, 169, 24, 12, white);
        box(x - 25, 155, 50, 13, 0xfffa6c47, 7);
        box(x - 6, 155, 12, 23, 0xff153f39, 2);
      }
      for (double x = 20; x < w; x += 66) {
        box(x - 2, 0, 4, 20, black);
        oval(x, 27, 14, 18, 0xffde4725);
        oval(x, 26, 10, 15, 0xffffa344);
        box(x - 6, 8, 12, 5, black, 2);
        box(x - 6, 43, 12, 5, black, 2);
      }
    }
  }
}
