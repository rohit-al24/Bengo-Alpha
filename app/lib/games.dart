part of 'main.dart';

class GameBanner extends StatelessWidget {
  const GameBanner(this.index, this.name, this.detail, this.tap, {super.key});
  final int index;
  final String name, detail;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final w = box.maxWidth;
      final height = (w * .25).clamp(108.0, 138.0);
      final imageWidth = height * 7.5;
      final alignment = [.77, .77, .87, .73, .74][index];
      final offset = (w * .75 - imageWidth * alignment).clamp(
        w - imageWidth,
        0.0,
      );
      return Semantics(
        button: true,
        label: '$name · $detail',
        onTap: tap,
        excludeSemantics: true,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: depth,
            color: night,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: offset,
                top: -index * (height + 2) - 1,
                width: imageWidth,
                height: (height + 2) * 5,
                child: Image.asset(
                  'assets/games.png',
                  excludeFromSemantics: true,
                  fit: BoxFit.fill,
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xf5090a22),
                      Color(0xba101029),
                      Color(0x00101029),
                    ],
                    stops: [0, .39, .72],
                  ),
                ),
              ),
              IgnorePointer(
                child: Motion(
                  (t) => CustomPaint(painter: GameLight(index, t)),
                  seconds: 5,
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: w * .38,
                  top: 10,
                  bottom: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.6,
                        ),
                      ),
                    ),
                    gap(6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        detail,
                        style: const TextStyle(
                          color: Color(0xffe1e9ff),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    gap(9),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: [
                              lilac,
                              const Color(0xffffd9bc),
                              mint,
                              const Color(0xffcee8ff),
                              butter,
                            ][index],
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_arrow_rounded,
                                color: ink,
                                size: 16,
                              ),
                              gap(4),
                              txt(
                                index == 0
                                    ? 'Create room'
                                    : index > 2
                                    ? 'Invite friends'
                                    : 'Play now',
                                13,
                                ink,
                                FontWeight.w900,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: tap),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class GameLight extends CustomPainter {
  GameLight(this.game, this.t);
  final int game;
  final double t;
  @override
  bool shouldRepaint(GameLight old) => old.t != t || old.game != game;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..blendMode = BlendMode.plus;
    final color = [
      const Color(0xffffb1ea),
      const Color(0xffffead2),
      const Color(0xffffb93a),
      const Color(0xff94eeff),
      const Color(0xffffce76),
    ][game];
    final center = Offset(s.width * .75, s.height * .45);
    final glow = Rect.fromCircle(center: center, radius: s.height * .62);
    p.shader = RadialGradient(
      colors: [
        color.withValues(alpha: .18 + .14 * math.sin(t * 3)),
        Colors.transparent,
      ],
    ).createShader(glow);
    c.drawOval(glow, p);
    p.shader = null;
    for (int i = 0; i < 21; i++) {
      final f = (t / (2 * math.pi) * (1 + i % 2) + i * .367) % 1;
      final a = math.sin(f * math.pi);
      final x = s.width * (.42 + (i * .217) % .58) + 8 * math.sin(t * 2 + i);
      p.color = color.withValues(alpha: a * .83);
      if (game == 3) {
        final v = Offset(
          math.cos(i * 11) * s.width * .25,
          math.sin(i * 11) * s.height * .6,
        );
        c.drawLine(
          center + v * f,
          center + v * (f + .09),
          p..strokeWidth = 1.5,
        );
      } else if (game == 1) {
        if (i % 4 != 0) continue;
        final pos = Offset(x, s.height * (.52 - f * .52));
        c.drawPath(
          Path()
            ..moveTo(pos.dx, pos.dy)
            ..relativeCubicTo(-8, -6, 8, -11, 2, -19),
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
        );
      } else if (game == 0) {
        c.save();
        c.translate(x, f * s.height);
        c.rotate(t + i);
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 6, height: 2.8),
          p,
        );
        c.restore();
      } else {
        final pos = Offset(x, (1 - f) * s.height);
        c.drawCircle(pos, 1.7 * a, p);
        if (game == 4) {
          c.drawLine(pos - Offset(0, 5 * a), pos + Offset(0, 5 * a), p);
          c.drawLine(pos - Offset(4 * a, 0), pos + Offset(4 * a, 0), p);
        }
      }
    }
  }
}

extension GameRewards on Hub {
  void beginPairs() => run(() async {
    if (needsPack('arcade')) return;
    lantern = await api('lantern/start', {});
    go('Pairs');
  });
  Widget battleReward(Obj reward) {
    final details = jsonDecode(reward['detail']) as Obj;
    final total = reward['xp'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final e in details.entries)
              if (e.value > 0) pill('${e.key} +${e.value}'),
          ],
        ),
        gap(12),
        if (reward['claimed'] == 1)
          Center(child: pill('Claimed +$total XP', color: butter))
        else
          action(
            'Claim $total XP',
            Icons.redeem_rounded,
            () => run(() async {
              final result = await api('battle/claim', {'id': reward['room']});
              me['xp'] = result['xp'];
              reward['claimed'] = 1;
              data['pendingBattles']?.removeWhere(
                (r) => r['room'] == reward['room'],
              );
              if (result['added'] > 0) {
                celebrate('xp', value: result['added']);
              } else {
                toast('Already claimed');
              }
            }),
          ),
      ],
    );
  }
}
