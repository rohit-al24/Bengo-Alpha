part of 'main.dart';

const violet = Color(0xff8b48f9);
const lilac = Color(0xffeeeaff);
const night = Color(0xff201457);
const glow = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xffac68ff), Color(0xff6040ed), Color(0xff4924c6)],
);
const depth = [
  BoxShadow(color: Color(0x226743cc), offset: Offset(0, 9), blurRadius: 23),
  BoxShadow(color: Color(0x156743cc), offset: Offset(0, 3)),
];
const faces = [
  'Fox',
  'Bunny',
  'Bear',
  'Cat',
  'Panda',
  'Kitten',
  'Ren',
  'Maya',
  'Sora',
  'Maple',
  'Mochi',
  'Byte',
];
Widget userIcon(int i, double size) => collectible(i % 6, size, animals: i < 6);
Widget face(int i, [double size = 46]) => i >= 6
    ? collectible(i - 6, size)
    : SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: Companion(i)),
      );

class Companion extends CustomPainter {
  final int i;
  Companion(this.i);
  @override
  bool shouldRepaint(Companion old) => i != old.i;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    c.translate(50, 53);
    const colors = [
      Color(0xffff8938),
      Color(0xffff8ec2),
      Color(0xffab694c),
      Color(0xff8d60f7),
      Color(0xffe1e1fc),
      Color(0xff33bcbc),
    ];
    const milk = Color(0xfffff9f1);
    const dark = Color(0xff281c45);
    final fur = colors[i], panda = i == 4;
    void oval(
      double x,
      double y,
      double w,
      double h,
      Color color, {
      bool shine = false,
    }) {
      final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
      final p = Paint()..color = color;
      if (shine) {
        p.shader = RadialGradient(
          center: const Alignment(-.26, -.48),
          radius: .82,
          colors: [
            Color.lerp(color, Colors.white, .38)!,
            color,
            Color.lerp(color, night, .28)!,
          ],
          stops: const [0, .63, 1],
        ).createShader(r);
      }
      c.drawOval(r, p);
    }

    c.drawOval(
      const Rect.fromLTWH(-34, 33, 68, 7),
      Paint()
        ..color = const Color(0x48442887)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    for (final k in [-1.0, 1.0]) {
      c.save();
      c.scale(k, 1);
      if (i == 1 || i == 2 || panda) {
        c.translate(i == 1 ? 18 : 27, -26);
        c.rotate(i == 1 ? 0.32 : .7);
        oval(
          0,
          0,
          i == 1 ? 20 : 28,
          i == 1 ? 51 : 30,
          panda ? dark : fur,
          shine: true,
        );
        if (!panda) oval(0, -1, 12, i == 1 ? 35 : 20, const Color(0xffffc4c9));
      } else {
        final ear = Path()
          ..moveTo(8, -20)
          ..quadraticBezierTo(36, -54, 39, -39)
          ..quadraticBezierTo(44, -20, 38, 3)
          ..close();
        c.drawPath(
          ear,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Color.lerp(fur, Colors.white, .5)!,
                fur,
                Color.lerp(fur, night, .32)!,
              ],
            ).createShader(ear.getBounds()),
        );
        c.drawPath(
          Path()
            ..moveTo(20, -21)
            ..quadraticBezierTo(35, -42, 35, -32)
            ..lineTo(35, -9)
            ..close(),
          Paint()..color = const Color(0xff814269),
        );
      }
      c.restore();
    }
    oval(0, 2, 86, 69, fur, shine: true);
    if (i == 0) {
      final cheeks = Path()
        ..moveTo(-43, 4)
        ..quadraticBezierTo(-27, -2, 0, 16)
        ..quadraticBezierTo(29, -2, 43, 4)
        ..cubicTo(40, 46, -40, 46, -43, 4);
      c.drawPath(
        cheeks,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [milk, Color(0xffffddbb)],
          ).createShader(cheeks.getBounds()),
      );
    } else if (i == 2) {
      oval(0, 14, 37, 29, const Color(0xffffddb4), shine: true);
    }
    for (final k in [-1.0, 1.0]) {
      c.save();
      c.scale(k, 1);
      if (panda) oval(17, 4, 22, 24, dark);
      if (i == 0) oval(16, -10, 8, 4, milk);
      oval(16, 2, 8.8, 12, panda ? Colors.black : dark, shine: true);
      oval(14.6, .1, 3.1, 3.1, Colors.white);
      oval(26, 11, 10, 5, const Color(0xbfff8290));
      c.drawPath(
        Path()
          ..moveTo(0, 12)
          ..quadraticBezierTo(4, 19, 8, 13),
        Paint()
          ..color = dark
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
      c.restore();
    }
    oval(0, 10, 8, 5, dark, shine: true);
    oval(-11, -21, 11, 4, const Color(0x55ffffff));
  }
}

class Motion extends StatefulWidget {
  const Motion(this.builder, {super.key, this.seconds = 6});
  final Widget Function(double) builder;
  final int seconds;
  @override
  State<Motion> createState() => _MotionState();
}

class _MotionState extends State<Motion> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  )..repeat();
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: MediaQuery.disableAnimationsOf(context)
        ? widget.builder(0)
        : AnimatedBuilder(
            animation: clock,
            builder: (_, child) => widget.builder(clock.value * 2 * math.pi),
          ),
  );
}

class Ribbons extends CustomPainter {
  final double t;
  final bool voice;
  final double energy;
  Ribbons(this.t, {this.voice = false, this.energy = 1});
  @override
  bool shouldRepaint(Ribbons old) => old.t != t || old.energy != energy;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    const palette = [
      Color(0xff3e32b9),
      Color(0xff5445f5),
      Color(0xff6b84ff),
      Color(0xffa47cff),
      Color(0xffd28fff),
    ];
    if (voice) {
      final bounds = Offset.zero & s;
      for (int j = 0; j < 24; j++) {
        final p = Path();
        for (int k = 0; k <= 100; k++) {
          final u = k / 100, v = j / 24;
          final y =
              h *
              (.5 +
                  math.sin(u * math.pi) *
                      (.35 *
                              energy *
                              math.sin(u * 8 + t * 2 + v * 2.9) *
                              math.cos(3 * u - v * 2 + t) +
                          .09 * math.sin(19 * u - t * 2 + v * 4)));
          if (k == 0) {
            p.moveTo(0, y);
          } else {
            p.lineTo(w * u, y);
          }
        }
        c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = j % 6 == 0 ? 2 : 1.2
            ..shader = LinearGradient(
              colors: [
                const Color(0x004232ff),
                jade.withValues(alpha: .48),
                const Color(0xffa341ff),
                const Color(0x998562ff),
                const Color(0x00b161ff),
              ],
            ).createShader(bounds),
        );
      }
      return;
    }
    c.drawColor(night, BlendMode.srcOver);
    for (int i = 0; i < 5; i++) {
      final a = h * (.27 + i * .075), v = math.sin(t + .35 * i);
      final p = Path()
        ..moveTo(0, a)
        ..cubicTo(
          w * .35,
          a + h * (.53 + .08 * v),
          w * .68,
          a - h * (.51 + .17 * v),
          w,
          a - h * (.17 - .04 * v),
        )
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            colors: [
              palette[i],
              Color.lerp(palette[i], Colors.white, .26)!,
              palette[i],
            ],
          ).createShader(p.getBounds()),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(0, h * .74)
        ..cubicTo(w * .34, h * 1.1, w * .73, h * .59, w, h * .71)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = night,
    );
    for (int i = 0; i < 14; i++) {
      final x = w * (.047 + i * .071),
          y = h * (.18 + .14 * math.sin(i * 11 + t));
      c.drawCircle(
        Offset(x, y),
        1 + i % 3 * .55,
        Paint()..color = const Color(0xafffffff),
      );
    }
  }
}

Widget waveBanner({
  required String heading,
  required String detail,
  required VoidCallback onTap,
  bool auth = false,
}) => Semantics(
  button: true,
  label: 'Practise with Yuki',
  child: GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: depth,
        color: night,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Motion((t) => CustomPaint(painter: Ribbons(t))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 19, 12, 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          fontSize: auth ? 29 : 23,
                          letterSpacing: -.8,
                          height: 1.12,
                          shadows: const [Shadow(color: night, blurRadius: 8)],
                        ),
                      ),
                      gap(12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: txt(detail, 13, jade, FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);
Widget dock(
  List<String> tabs,
  int selected,
  ValueChanged<int>? tap, {
  bool recording = false,
}) => SafeArea(
  top: false,
  child: Center(
    heightFactor: 1,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 555),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x32334470),
            blurRadius: 24,
            offset: Offset(0, 5),
          ),
        ],
      ),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xcfffffff), Color(0xa8f5faff)],
              ),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: const Color(0xe6ffffff)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                children: [
                  for (int j = 0; j < tabs.length; j++)
                    Expanded(
                      child: Semantics(
                        selected: selected == j,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: tap == null ? null : () => tap(j),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                  horizontal: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: j == selected
                                      ? lilac
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: j == 2
                                    ? Container(
                                        width: 34,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          gradient: recording
                                              ? const LinearGradient(
                                                  colors: [
                                                    Color(0xffff7959),
                                                    Color(0xffc92b62),
                                                  ],
                                                )
                                              : glow,
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          boxShadow: depth,
                                        ),
                                        child: Icon(
                                          recording
                                              ? Icons.pause_rounded
                                              : Icons.graphic_eq_rounded,
                                          color: Colors.white,
                                          size: 21,
                                        ),
                                      )
                                    : Icon(
                                        [
                                          Icons.home_rounded,
                                          Icons.route_rounded,
                                          Icons.graphic_eq_rounded,
                                          Icons.sports_esports_rounded,
                                          Icons.groups_rounded,
                                        ][j],
                                        color: selected == j ? jade : muted,
                                        size: 26,
                                      ),
                              ),
                              FittedBox(
                                child: txt(
                                  tabs[j],
                                  11,
                                  j == selected || j == 2 ? jade : muted,
                                  FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

class Sparks extends CustomPainter {
  final double v;
  final String kind;
  Sparks(this.v, this.kind);
  @override
  bool shouldRepaint(Sparks old) => old.v != v;
  @override
  void paint(Canvas c, Size s) {
    final random = math.Random(654);
    final gold = kind == 'xp', fire = kind == 'fire';
    for (int i = 0; i < (gold ? 19 : 68); i++) {
      final f = ((v - random.nextDouble() * .26) / .74).clamp(0.0, 1.0);
      final speed = random.nextDouble(), spread = random.nextDouble() - .5;
      final size = 3 + random.nextDouble() * 5;
      final angle = random.nextDouble() * 6.28;
      if (f <= 0 || f >= 1) continue;
      final x =
          s.width * .5 +
          spread * (fire ? 130 : s.width * 1.4) * math.sin(f * 1.9);
      final y = gold
          ? s.height * (.48 - f * (.64 + .24 * speed))
          : fire
          ? 165 - f * (75 + 100 * speed)
          : s.height * (.39 - f * (.75 + speed * .8) + f * f * 1.95);
      c.save();
      c.translate(x, y);
      c.rotate(angle + f * 8);
      if (gold) {
        c.scale(.23 + .77 * math.cos(angle + f * 10).abs(), 1);
        c.drawCircle(
          const Offset(0, 2),
          size * 2,
          Paint()..color = const Color(0xffbb6609),
        );
        c.drawCircle(
          Offset.zero,
          size * 2,
          Paint()
            ..shader =
                const LinearGradient(
                  colors: [
                    Color(0xffffb727),
                    Color(0xfffffcac),
                    Color(0xffffae17),
                  ],
                ).createShader(
                  Rect.fromCircle(center: Offset.zero, radius: size * 2),
                ),
        );
        c.drawCircle(
          Offset.zero,
          size * 1.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xffd78c10)
            ..strokeWidth = 1.7,
        );
        final star = Path();
        for (int k = 0; k < 10; k++) {
          final a = k * math.pi / 5, r = (k.isEven ? 1.15 : .56) * size;
          star.lineTo(r * math.sin(a), -r * math.cos(a));
        }
        c.drawPath(star, Paint()..color = const Color(0xffed981b));
      } else {
        final color = fire
            ? (i.isEven ? butter : const Color(0xffff7834))
            : [
                jade,
                violet,
                butter,
                const Color(0xffff6cba),
                const Color(0xff25bbe5),
              ][i % 5];
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: size,
              height: size * (fire ? 1 : 2),
            ),
            Radius.circular(fire ? 8 : 2),
          ),
          Paint()..color = color.withValues(alpha: 1 - f * f),
        );
      }
      c.restore();
    }
  }
}

extension Awards on Hub {
  void celebrate(String kind, {int value = 0}) {
    if (!mounted || data.isEmpty) return;
    final owner = me['id'],
        success = kind == 'welcome',
        fire = kind == 'fire',
        coins = kind == 'xp';
    final reduce = MediaQuery.disableAnimationsOf(context);
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: Material(
            color: Colors.transparent,
            child: TweenAnimationBuilder<double>(
              duration: Duration(
                milliseconds: coins && value == 2 ? 920 : 1730,
              ),
              tween: Tween(begin: 0, end: 1),
              onEnd: () {
                entry.remove();
                entry.dispose();
              },
              builder: (_, t, child) {
                if (!mounted || owner != me['id']) {
                  return const SizedBox.shrink();
                }
                final a = reduce ? 0.8 : t;
                final p = Curves.easeOutBack.transform(
                  (a * 3.6).clamp(0.0, 1.0),
                );
                final text = success
                    ? (signingUp ? 'Account created' : 'Welcome back!')
                    : fire
                    ? '$value day streak'
                    : coins
                    ? '+${(value * Curves.easeOut.transform((a * 1.8).clamp(0.0, 1.0))).round()} XP'
                    : 'Test complete!';
                return Opacity(
                  opacity: ((1 - t) * 5).clamp(0.0, 1.0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (success)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: .4 + a,
                              colors: const [
                                Colors.white,
                                Color(0xffe2dafd),
                                Color(0x88845aff),
                              ],
                            ),
                          ),
                        ),
                      if (!reduce) CustomPaint(painter: Sparks(a, kind)),
                      Align(
                        alignment: success
                            ? Alignment.center
                            : fire
                            ? const Alignment(0, -.79)
                            : coins
                            ? const Alignment(0, -.39)
                            : const Alignment(0, -.06),
                        child: Transform.scale(
                          scale: p,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(32),
                              boxShadow: depth,
                            ),
                            child: Flex(
                              direction: success
                                  ? Axis.vertical
                                  : Axis.horizontal,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (success)
                                  Container(
                                    width: 70,
                                    height: 70,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: glow,
                                      boxShadow: depth,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 48,
                                    ),
                                  )
                                else
                                  Transform.rotate(
                                    angle: fire ? 0.1 * math.sin(30 * a) : 0,
                                    child: Icon(
                                      fire
                                          ? Icons.local_fire_department_rounded
                                          : coins
                                          ? Icons.stars_rounded
                                          : Icons.celebration_rounded,
                                      size: 35,
                                      color: fire
                                          ? const Color(0xffff6626)
                                          : coins
                                          ? const Color(0xffffa300)
                                          : violet,
                                    ),
                                  ),
                                gap(9),
                                Flexible(
                                  child: txt(text, 20, ink, FontWeight.w900),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
  }

  void progress(Obj fresh, {bool coins = true}) {
    final old = data;
    data = fresh;
    if (old['user']?['id'] != me['id']) return;
    final earned = me['xp'] - old['user']['xp'];
    if (fresh['streak'] > old['streak']) {
      celebrate('fire', value: fresh['streak']);
    }
    if (coins && earned > 0) celebrate('xp', value: earned);
  }
}

Widget spinner() => Motion(
  (t) => SizedBox.square(
    dimension: 100,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (int i = 0; i < 7; i++)
          Transform.rotate(
            angle: t + i * 2 * math.pi / 7,
            child: Transform.translate(
              offset: Offset(0, -32 + 5 * math.sin(t * 2 + i)),
              child: Container(
                width: 17,
                height: 27,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Color.lerp(jade, const Color(0xffcf48f3), i / 6),
                ),
              ),
            ),
          ),
      ],
    ),
  ),
  seconds: 2,
);

extension Profiles on Hub {
  Widget avatars() => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final i in [6, 7, 8, 9, 10, 11, 0, 1, 2, 3, 4, 5])
        Semantics(
          button: true,
          selected:
              i == avatar &&
              draftPhoto == null &&
              (photoChanged || me['portrait'] == null),
          label: faces[i],
          child: GestureDetector(
            onTap: () => update(() {
              avatar = i;
              draftPhoto = null;
              photoChanged = true;
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              decoration: BoxDecoration(
                color:
                    i == avatar &&
                        draftPhoto == null &&
                        (photoChanged || me['portrait'] == null)
                    ? lilac
                    : paper,
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color:
                      i == avatar &&
                          draftPhoto == null &&
                          (photoChanged || me['portrait'] == null)
                      ? jade
                      : Colors.transparent,
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: userIcon(i, 43),
            ),
          ),
        ),
    ],
  );
}
