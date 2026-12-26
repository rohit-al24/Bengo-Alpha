part of 'main.dart';

const _sealColors = [
  Color(0xffb9442d),
  Color(0xff7042aa),
  Color(0xff116a61),
  Color(0xff305590),
  Color(0xff91651f),
];
String sealName(Obj s) =>
    '${cities[s["level"]]} stamp for ${s["title"] ?? "Lesson ${s['number']}"}';

class LessonSeal extends StatelessWidget {
  const LessonSeal(this.stamp, {super.key, this.size = 72});
  final Obj stamp;
  final double size;
  @override
  Widget build(BuildContext context) {
    final n = stamp['number'] as int,
        l = levels.indexOf(stamp['level']),
        earned = stamp['earned'] == true;
    final i = ((n - 1) % 25 + l * 5) % 25;
    return Semantics(
      label: '${sealName(stamp)} · ${earned ? "earned" : "locked"}',
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              enabled: !earned,
              imageFilter: ui.ImageFilter.blur(
                sigmaX: size * .038,
                sigmaY: size * .038,
              ),
              child: Image.asset(
                'assets/stamps/$i.webp',
                width: size,
                height: size,
                fit: BoxFit.contain,
              ),
            ),

            if (size > 36)
              Align(
                alignment: Alignment.bottomRight,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: size * .086,
                    vertical: size * .02,
                  ),
                  decoration: BoxDecoration(
                    color: earned ? _sealColors[l] : muted,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: txt(
                    '$n',
                    math.min(17, size * .17),
                    Colors.white,
                    FontWeight.w900,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension Milestones on Hub {
  List<Obj> get seals => List<Obj>.from(data['stamps'] ?? []);
  List<Obj> get certificates => List<Obj>.from(data['certificates'] ?? []);
  Obj? sealFor(Obj lesson) => seals
      .where(
        (s) => s['level'] == lesson['level'] && s['number'] == lesson['number'],
      )
      .firstOrNull;
  Widget albums(List<Obj> list, {bool mine = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in levels)
        if (list.any((s) => s['level'] == l))
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              initiallyExpanded:
                  l == (mine ? me['level'] : list.first['level']),
              leading: Icon(
                Icons.location_on,
                color: _sealColors[levels.indexOf(l)],
              ),
              title: txt('${cities[l]} · $l', 16),
              trailing: pill(
                mine
                    ? '${list.where((s) => s["level"] == l && s["earned"]).length} / ${list.where((s) => s["level"] == l).length}'
                    : '${list.where((s) => s["level"] == l).length}',
              ),
              children: [
                Wrap(
                  spacing: 9,
                  runSpacing: 12,
                  children: [
                    for (final s in list.where((s) => s['level'] == l))
                      InkWell(
                        onTap: () => showSeal(s),
                        child: LessonSeal(s, size: 65),
                      ),
                  ],
                ),
                gap(),
              ],
            ),
          ),
    ],
  );
  Widget galleryLink() => tile(
    'Lesson stamps',
    '${seals.where((s) => s["earned"]).length} collected · View by city',
    Icons.local_post_office_rounded,
    () => go('Stamps'),
    color: butter,
  );
  Widget certLink() => tile(
    'Certificates',
    '${certificates.where((c) => c["available"]).length} unlocked',
    Icons.workspace_premium,
    () => go('Certificates'),
  );
  List<Widget> stampBook() => [
    const Vista(
      'Stamp book',
      'One lesson · Three tests',
      Icons.local_post_office,
    ),
    gap(),
    panel([
      sub(
        'Finish vocabulary, grammar and kanji for the same lesson to earn its stamp.',
      ),
      albums(seals, mine: true),
    ]),
  ];
  List<Widget> certificateBook() => [
    const Vista(
      'Certificates',
      'Your learning milestones',
      Icons.workspace_premium,
    ),
    gap(),
    if (certificates.isEmpty)
      panel([sub('Your school hasn’t published any certificates yet.')]),
    for (final cert in certificates) ...[
      panel([
        CertificateHeading(cert),
        gap(),
        meter(cert['progress'] / cert['count']),
        gap(),
        sub('${cert["progress"]} / ${cert["count"]} tests completed'),
        gap(),
        if (cert['available'])
          action(
            cert['updated'] == true
                ? 'Claim new design'
                : cert['issued']
                ? 'Open certificate'
                : 'Claim certificate',
            Icons.workspace_premium,
            () => showCertificate(cert),
          )
        else
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: txt('Required tests'),
              children: [
                for (final r in cert['requirements'] ?? [])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: txt('${r["level"]} · Lesson ${r["number"]}'),
                    subtitle: sub(
                      r['kind'] == 'word' ? 'Vocabulary' : r['kind'],
                    ),
                    trailing: Icon(
                      r['done'] ? Icons.check_circle : Icons.circle_outlined,
                      color: r['done'] ? jade : muted,
                    ),
                  ),
              ],
            ),
          ),
      ]),
      gap(),
    ],
  ];
  Future<void> showSeal(Obj s, {bool reveal = false}) => showDialog<void>(
    context: context,
    barrierDismissible: !reveal,
    builder: (_) => StampDialog(s, reveal),
  );
  Future<void> showCertificate(Obj c) async {
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: txt(c['title'], 22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 760),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.rotate(
                angle: (v - 1) * .6,
                child: Transform.scale(scale: v, child: child),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                size: 100,
                color: Color(0xffd79625),
              ),
            ),
            gap(),
            label(c['issued'] ? 'Certificate earned' : 'Certificate unlocked'),
            gap(),
            txt(c['printed'] ?? me[c['field']], 19),
            gap(),
            sub('Open the PDF to save or share it.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Open PDF'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    try {
      final response = await api('certificate', {'id': c['id']});
      if (!mounted) return;
      update(() {
        c['issued'] = true;
        c['updated'] = false;
        c['printed'] = response['name'];
      });
      final url = Uri.parse(defaultServer()).resolve(response['url']);
      if (!await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      )) {
        throw 'Please allow a new tab and try again.';
      }
    } catch (e) {
      toast(e);
    }
  }

  Future<void> revealAwards(Obj old) async {
    final prior = List<Obj>.from(old['stamps'] ?? []),
        priorCert = List<Obj>.from(old['certificates'] ?? []);
    for (final s in seals.where(
      (s) =>
          s['earned'] && prior.any((x) => x['key'] == s['key'] && !x['earned']),
    )) {
      if (!mounted) return;
      await showSeal(s, reveal: true);
    }
    for (final c in certificates.where(
      (c) =>
          c['available'] &&
          priorCert.any((x) => x['id'] == c['id'] && !x['available']),
    )) {
      if (!mounted) return;
      await showCertificate(c);
    }
  }
}

class StampDialog extends StatefulWidget {
  const StampDialog(this.seal, this.reveal, {super.key});
  final Obj seal;
  final bool reveal;
  @override
  State<StampDialog> createState() => _StampDialogState();
}

class _StampDialogState extends State<StampDialog> {
  final dots = <Offset>[];
  final covered = <int>{};
  late bool hidden = widget.reveal;
  void uncover() {
    if (!hidden) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => hidden = false);
  }

  void scratch(Offset p, double size) {
    if (!hidden) return;
    final step = size / 10;
    if ((p - Offset(size / 2, size / 2)).distance > size * .5) return;
    if (dots.isNotEmpty && (p - dots.last).distance < 3) return;
    setState(() {
      dots.add(p);
      for (int i = 0; i < 100; i++) {
        if ((Offset((i % 10 + .5) * step, (i ~/ 10 + .5) * step) - p).distance <
            size * .12) {
          covered.add(i);
        }
      }
    });
    if (covered.length >= 42) uncover();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.seal;
    final size = math.min(196.0, MediaQuery.sizeOf(context).width * .52);
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            label(
              hidden
                  ? 'Scratch to reveal'
                  : s['earned']
                  ? 'Stamp collected'
                  : 'Lesson stamp',
            ),
            gap(),
            GestureDetector(
              onPanStart: (d) => scratch(d.localPosition, size),
              onPanUpdate: (d) => scratch(d.localPosition, size),
              child: Stack(
                children: [
                  TweenAnimationBuilder<double>(
                    key: ValueKey(hidden),
                    tween: Tween(begin: hidden ? 1 : 1.38, end: 1),
                    duration: const Duration(milliseconds: 540),
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) => Transform.rotate(
                      angle: (1 - v) * .6,
                      child: Transform.scale(scale: v, child: child),
                    ),
                    child: LessonSeal(s, size: size),
                  ),
                  if (hidden)
                    Positioned.fill(
                      child: CustomPaint(painter: ScratchFilm(List.of(dots))),
                    ),
                ],
              ),
            ),
            gap(18),
            txt(sealName(s), 19),
            sub('${s["level"]} · Lesson ${s["number"]}'),
            gap(),
            if (!hidden)
              for (final k in ['word', 'grammar', 'kanji'])
                Row(
                  children: [
                    Icon(
                      s['passed'].contains(k)
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: s['passed'].contains(k) ? jade : muted,
                    ),
                    gap(10),
                    txt(
                      k == 'word'
                          ? 'Vocabulary'
                          : k == 'grammar'
                          ? 'Grammar'
                          : 'Kanji',
                    ),
                  ],
                ),
            gap(),
            action(
              hidden ? 'Reveal stamp' : 'Done',
              hidden ? Icons.auto_awesome : Icons.check,
              hidden ? uncover : () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class ScratchFilm extends CustomPainter {
  ScratchFilm(this.dots);
  final List<Offset> dots;
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.saveLayer(rect, Paint());
    c.drawOval(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xff7655bc),
            Color(0xffddd3ff),
            Color(0xff8665d9),
            Color(0xff41308a),
          ],
        ).createShader(rect),
    );
    c.drawCircle(
      s.center(Offset.zero),
      s.width * .44,
      Paint()
        ..color = Colors.white70
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final text = TextPainter(
      text: const TextSpan(
        text: '旅',
        style: TextStyle(
          color: Colors.white,
          fontSize: 52,
          fontFamily: 'BenJP',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      c,
      s.center(Offset.zero) - Offset(text.width / 2, text.height / 2),
    );
    text.dispose();
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final p in dots) {
      c.drawCircle(p, s.width * .12, clear);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(ScratchFilm old) => old.dots.length != dots.length;
}
