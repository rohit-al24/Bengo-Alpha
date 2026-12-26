part of 'main.dart';

const medals = ['New', 'Bronze', 'Silver', 'Gold', 'Master'];
const metals = [
  Color(0xff656686),
  Color(0xffa75832),
  Color(0xff456784),
  Color(0xff945b00),
  Color(0xff105c4c),
];
const vaultPaper = [
  Color(0xffeeecfa),
  Color(0xffffdfc9),
  Color(0xffdae9f8),
  Color(0xffffe6a3),
  Color(0xffbfefda),
];

class VaultCard extends StatelessWidget {
  const VaultCard({
    super.key,
    required this.item,
    required this.tier,
    required this.open,
  });
  final Obj item;
  final int tier;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final tone = metals[tier];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(19),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, vaultPaper[tier]],
            ),
            border: Border.all(color: tone.withValues(alpha: .32), width: 1.4),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      item['weak'] == 1
                          ? Icons.bookmark
                          : Icons.workspace_premium,
                      size: 17,
                      color: tone,
                    ),
                    gap(4),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: txt(medals[tier], 13, tone, FontWeight.w900),
                      ),
                    ),
                    txt(item['level'], 11, tone),
                  ],
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: txt(item['jp'], 30, ink, FontWeight.w900),
                  ),
                ),
                Text(
                  item['kana'],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tone),
                ),
                gap(10),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i < tier
                                ? tone
                                : tone.withValues(alpha: .13),
                            borderRadius: BorderRadius.circular(3),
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
  }
}

extension Recall on Hub {
  Future<void> recallCards(List<Obj> deck) async {
    await showDialog<void>(
      context: context,
      builder: (c) => RecallDialog(host: this, deck: deck),
    );
    if (mounted && page == 'Collection') {
      run(() async {
        final fresh = await api('collection');
        if (page == 'Collection') {
          extra = fresh;
          cardPage = 0;
        }
      });
    }
  }
}

class RecallDialog extends StatefulWidget {
  const RecallDialog({super.key, required this.host, required this.deck});
  final Hub host;
  final List<Obj> deck;
  @override
  State<RecallDialog> createState() => _RecallDialogState();
}

class _RecallDialogState extends State<RecallDialog> {
  late final items = [...widget.deck];
  final repeated = <int>{};
  int index = 0;
  bool back = false, saving = false;
  String error = '';
  Future<void> rate(String rating) async {
    if (saving || !back || index >= items.length) return;
    final x = items[index], h = widget.host;
    setState(() {
      saving = true;
      error = '';
    });
    try {
      final fresh = await h.api('confidence', {
        'cid': x['id'],
        'rating': rating,
      });
      if (!mounted) return;
      h.progress(fresh);
      if (rating == 'Again' && repeated.add(x['id'])) items.add(x);
      setState(() {
        back = false;
        index++;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.host;
    if (index == items.length) {
      return AlertDialog(
        title: title('Practice complete'),
        content: txt(
          '${widget.deck.length} reviewed · ${repeated.length} revisited',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      );
    }
    final x = items[index];
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: label('Recall  ·  ${index + 1} / ${items.length}'),
                  ),
                  IconButton(
                    onPressed: () => h.say(x['kana']),
                    icon: const Icon(Icons.volume_up),
                  ),
                  IconButton(
                    onPressed: saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              meter(index / items.length),
              gap(),
              GestureDetector(
                onTap: saving ? null : () => setState(() => back = !back),
                onHorizontalDragEnd: (d) {
                  if (!back) {
                    setState(() => back = true);
                  } else if ((d.primaryVelocity ?? 0).abs() > 100) {
                    rate(d.primaryVelocity! < 0 ? 'Again' : 'Easy');
                  }
                },
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(index),
                  tween: Tween(begin: 0, end: back ? 1 : 0),
                  duration: const Duration(milliseconds: 350),
                  builder: (_, v, child) {
                    final answer = v > .5;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .001)
                        ..rotateY((answer ? v - 1 : v) * math.pi),
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 210),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: answer ? mint : lilac,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            label(answer ? 'Meaning' : 'What does this mean?'),
                            gap(),
                            if (answer) ...[
                              h.reading(x['jp'], x['kana'], 22),
                              gap(),
                              txt(h.meaning(x), 19),
                            ] else
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: txt(x['jp'], 40),
                              ),
                            gap(),
                            sub(answer ? '← Again     Easy →' : 'Tap to flip'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              gap(),
              if (error.isNotEmpty) txt(error, 14, red),
              if (saving)
                const LinearProgressIndicator()
              else if (back)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final r in ['Again', 'Hard', 'Easy'])
                      FilledButton.tonal(
                        onPressed: () => rate(r),
                        child: Text(r),
                      ),
                  ],
                )
              else
                action(
                  'Show meaning',
                  Icons.flip,
                  () => setState(() => back = true),
                ),
              if (back) sub('Again today · Hard tomorrow · Easy in 3 days'),
            ],
          ),
        ),
      ),
    );
  }
}

const _skies = [
  0xff692048,
  0xff103761,
  0xff8d3021,
  0xff312175,
  0xff004952,
  0xff24345c,
  0xff362752,
  0xff174657,
  0xff491e39,
];
const _lights = [
  0xffea5462,
  0xff3ab3d9,
  0xfff79542,
  0xff9272ef,
  0xff20beae,
  0xff8f91da,
  0xffd670a6,
  0xff5dbaa4,
  0xffe26937,
];

class ArcadeBanner extends StatelessWidget {
  const ArcadeBanner({
    super.key,
    required this.index,
    required this.name,
    required this.caption,
    required this.rounds,
    required this.reward,
    required this.open,
    this.scene = false,
    this.step = 0,
  });
  final int index, rounds, step;
  final String reward;
  final String name, caption;
  final bool scene;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final base = Color(_skies[index]), end = Color(_lights[index]);
    final icon = scene
        ? [
            Icons.luggage,
            Icons.train,
            Icons.hotel,
            Icons.shopping_bag,
            Icons.local_hospital,
            Icons.flight,
            Icons.business,
            Icons.school,
            Icons.ramen_dining,
          ][index]
        : badges[index];
    return Semantics(
      button: true,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: base.withValues(alpha: .18),
              offset: const Offset(0, 5),
              blurRadius: 9,
            ),
          ],
        ),
        child: Material(
          clipBehavior: Clip.antiAlias,
          color: base,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: open,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [base, base, end],
                        stops: const [0, .42, 1],
                        begin: Alignment.bottomLeft,
                        end: Alignment.topRight,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Motion(
                      (t) => CustomPaint(painter: ArcadeArt(index, t, scene)),
                      seconds: 7,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(17, 16, 12, 17),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            txt(
                              scene
                                  ? '$step / $rounds   •   $caption'
                                  : '$rounds ROUNDS   /   ${index == 8 ? "CO-OP" : "SOLO + FRIEND"}',
                              11,
                              Colors.white,
                              FontWeight.w800,
                            ),
                            gap(4),
                            txt(name, 20, Colors.white, FontWeight.w900),
                            gap(4),
                            txt(
                              reward,
                              12,
                              const Color(0xffffecac),
                              FontWeight.w900,
                            ),
                            if (!scene) ...[
                              gap(3),
                              txt(caption, 13, Colors.white),
                            ],
                          ],
                        ),
                      ),
                      gap(6),
                      SizedBox(
                        width: 70,
                        child: Motion(
                          (t) => Transform.translate(
                            offset: Offset(
                              index == 1 ? 5 * math.cos(t) : 0,
                              4 * math.sin(t),
                            ),
                            child: Transform.rotate(
                              angle: index == 6 ? 0.15 * math.sin(t) : 0,
                              child: Icon(
                                icon,
                                size: 50,
                                color: const Color(0xfffff3cb),
                                shadows: [
                                  Shadow(
                                    offset: const Offset(1, 4),
                                    color: base,
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          seconds: 4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ArcadeArt extends CustomPainter {
  ArcadeArt(this.i, this.t, this.scene);
  final int i;
  final double t;
  final bool scene;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()..color = const Color(0x30ffffff);
    c.drawCircle(Offset(w - 48, h * .48), 38, p);
    c.drawCircle(
      Offset(w - 48, h * .48),
      44,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    p.style = PaintingStyle.fill;
    if (scene || i == 5 || i == 8) {
      for (int j = 0; j < 6; j++) {
        final x = w - j * 34.0, y = h - (26 + j % 3 * 11);
        c.drawPath(
          Path()
            ..moveTo(x - 43, h)
            ..lineTo(x, y)
            ..lineTo(x + 43, h)
            ..close(),
          Paint()..color = const Color(0x3317133a),
        );
      }
      for (int j = 0; j < 12; j++) {
        final v = (t / (math.pi * 2) + j * .21) % 1;
        c.drawOval(
          Rect.fromCenter(
            center: Offset(
              w - j * 12 + 6 * math.cos(j + t),
              h * (i == 8 ? 1 - v : v),
            ),
            width: 5,
            height: 3,
          ),
          p..color = const Color(0x80ffe9ae),
        );
      }
    } else if (i == 2) {
      for (int j = 0; j < 3; j++) {
        final x = w - 59.0 + j * 12;
        c.drawPath(
          Path()
            ..moveTo(x, h * .33)
            ..relativeCubicTo(
              12 * math.cos(t + j),
              -16,
              -13,
              -23,
              6 * math.sin(t),
              -40,
            ),
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }
    } else if (i == 4) {
      for (int j = 0; j < 21; j++) {
        final a = 4 + 14 * (1 + math.sin(j * .72 + t * 2));
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w - j * 6.0, h * .55),
              width: 3,
              height: a,
            ),
            const Radius.circular(2),
          ),
          p,
        );
      }
    } else if (i == 3 || i == 7) {
      for (int j = 0; j < 9; j++) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              w - 130.0 + j % 3 * 38,
              h * .1 + 28 * (j ~/ 3) + 6 * math.sin(t + j),
              31,
              20,
            ),
            const Radius.circular(5),
          ),
          p..style = PaintingStyle.stroke,
        );
      }
    } else if (i == 6) {
      for (int j = 1; j < 4; j++) {
        c.drawCircle(
          Offset(w - 45, h * .5),
          j * 23 + 7 * math.cos(t),
          p..style = PaintingStyle.stroke,
        );
      }
    } else {
      for (int j = 0; j < 10; j++) {
        final a = Offset(w - (j * 33 + t * 60 / math.pi) % 120, h * j / 10);
        c.drawLine(
          a,
          a + Offset(60, i == 1 ? 0 : -38),
          p..strokeWidth = j % 3 + 1.0,
        );
      }
      if (i == 1) {
        c.drawLine(
          Offset(w - 160, h - 14),
          Offset(w, h - 14),
          p..strokeWidth = 3,
        );
      }
    }
  }

  @override
  bool shouldRepaint(ArcadeArt old) =>
      old.t != t || old.i != i || old.scene != scene;
}
